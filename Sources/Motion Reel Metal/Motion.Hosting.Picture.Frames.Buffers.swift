#if Timeline
    #if Metal && canImport(Metal) && canImport(AVFoundation)
        import CoreVideo
        import File_Cache
        import Hash_Table_Primitive
        import Metal
        import Picture_Store
        import Thread_Pool
        public import Motion
        public import Motion_Encoding
        public import Motion_Picture
        public import Picture
        public import Picture_Metal

        extension Motion.Hosting.Picture.Frames {
            /// Frames drawn on the GPU straight into the pixel buffers a movie's encoder takes, several in flight at
            /// once: asked for a frame, it starts the frames after it, up to `ahead` of them, each built on a thread of
            /// its own and drawn by the GPU while the CPU builds the next, and hands the frame over once the GPU is
            /// done. A picture equal to one of the last few drawn, or to one being drawn, is not drawn again: its frame
            /// is that one's buffer.
            /// Asked again for the frame it handed over last, it gives it again, so a draft that holds a frame over
            /// several asks draws it once.
            ///
            /// With a store, a frame is first looked for there under the key of its picture and `Form.buffer`, and
            /// when found is handed over as encoded pixels, not drawn. A frame drawn is kept there after it is handed
            /// over: the CPU reads its pixels back from the buffer and compresses them on a task of their own. The store's
            /// files are read and written on threads of a pool, never of the cooperative pool.
            ///
            /// The frames it starts are its own: a frame passed over is cancelled, and so is every frame still started
            /// when it goes.
            public actor Buffers {
                let context: Picture.Renderer.Metal.Owner
                let frames: Motion.Hosting.Picture.Frames
                let count: Int
                let ahead: Int
                var started: [Int: Task<Drawn, Never>] = [:]
                var next: Int = 0
                var last: (place: Int, frame: Drawn)?
                /// The pictures being drawn, with the frames waiting for them, and the last few drawn with their frames.
                var recent: [Hash.Once<Picture>: Recent] = [:]
                /// The pictures drawn, oldest first, of which the last `recently` are kept.
                var order: [Hash.Once<Picture>] = []
                /// The tasks keeping drawn frames in the store, still running or done.
                var keeping: [Task<Void, Never>] = []

                /// The threads the store's files are read and written on.
                let pool = Kernel.Thread.Pool.shared

                init(context: Picture.Renderer.Metal.Owner, frames: Motion.Hosting.Picture.Frames, count: Int, ahead: Int) {
                    self.context = context
                    self.frames = frames
                    self.count = count
                    self.ahead = ahead
                }

                isolated deinit {
                    for task in started.values { task.cancel() }
                }
            }

            /// The first `count` frames drawn through a Metal context into pixel buffers, `ahead` in flight, twice the
            /// workers without a count.
            public func buffers(through context: Picture.Renderer.Metal.Owner, first count: Cardinal, ahead: Cardinal? = nil) -> Buffers {
                Buffers(
                    context: context,
                    frames: self,
                    count: Int(clamping: count),
                    ahead: Swift.max(Int(clamping: ahead ?? Cardinal(UInt(2 * Int(clamping: workers)))), 1)
                )
            }
        }

        extension Motion.Hosting.Picture.Frames.Buffers {
            /// A frame drawn, or why it was not: the picture's building or the renderer's failure, as it came.
            typealias Drawn = Result<Motion.Encoding.Frame, Motion.Hosting.Picture.Frames.Error>

            /// The frame at a position, or nil from `count` on. A frame whose picture could not be built fails with
            /// `.building`, and one the GPU could not draw with `.renderer`, each with its reason and position.
            public func frame(at position: Ordinal) async throws(Motion.Hosting.Picture.Frames.Error) -> Motion.Encoding.Frame? {
                let place = Int(bitPattern: position)
                guard place >= 0, place < count else { return nil }
                if let last, last.place == place { return try last.frame.get() }
                if started[place] == nil { next = place }
                while next < Swift.min(place + ahead, count) {
                    if started[next] == nil { started[next] = start(next) }
                    next += 1
                }
                for early in started.keys where early < place { started.removeValue(forKey: early)?.cancel() }
                guard let task = started.removeValue(forKey: place) else { return nil }
                let frame = await task.value
                last = (place, frame)
                return try frame.get()
            }

            /// Waits until every frame drawn so far is kept in the store, so that a run that ends next loses none.
            public func kept() async {
                while let task = keeping.popLast() { await task.value }
            }

            /// The task that builds and draws the frame at a place.
            func start(_ place: Int) -> Task<Drawn, Never> {
                Task { await drawn(at: Ordinal(UInt(place))) }
            }

            /// The frame at a position: its picture built, and drawn on the GPU into a pixel buffer whose memory the
            /// GPU writes, or where the buffer has none, drawn through the context's renderer and handed over as
            /// encoded pixels for the encoder to copy; or why the picture could not be built or drawn.
            @concurrent
            func drawn(at position: Ordinal) async -> Drawn {
                let picture: Picture
                do throws(Typesetting.Error) {
                    picture = try await context.make(Picture.Making { [frames] kept throws(Typesetting.Error) in try frames.picture(position, kept) })
                } catch {
                    return .failure(.building(error, at: position))
                }
                let shown = Hash.Once(picture)
                switch await claim(shown) {
                case .drawn(let frame): return frame
                case .owner: break
                }
                let frame = await made(picture, at: position)
                await finished(shown, frame)
                return frame
            }

            /// The frame of a picture this frame claimed: read from the store, or drawn and kept there.
            @concurrent
            func made(_ picture: Picture, at position: Ordinal) async -> Drawn {
                let form = Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>.buffer
                let key = frames.store.flatMap { store in
                    form.name.flatMap { name in
                        store.key(picture, width: frames.width, height: frames.height, over: frames.background.pixel, form: name(position))
                    }
                }
                if let key, let bytes = await frames.store?.cache.bytes(for: key, on: pool), let raster = form.frame(bytes) {
                    return .success(.raster(raster))
                }
                let width = Int(clamping: frames.width)
                let height = Int(clamping: frames.height)
                let frame: Motion.Encoding.Frame
                if let buffer = Motion.Encoding.buffer(width: frames.width, height: frames.height),
                    let texture = Self.texture(over: buffer, width: width, height: height, on: context.device)
                {
                    do throws(Picture.Renderer.Error) {
                        try await context.draw(picture, width: frames.width, height: frames.height, over: frames.background.pixel, into: texture)
                    } catch {
                        return .failure(.renderer(error, at: position))
                    }
                    frame = .buffer(buffer)
                    if let key, let store = frames.store {
                        await keep(buffer, as: form, for: key, in: store)
                    }
                } else {
                    let blank = Raster<Picture.Pixel>(width: frames.width, height: frames.height, repeating: frames.background.pixel)
                    let raster: Raster<Pixel.BGRA>
                    do throws(Picture.Renderer.Error) {
                        raster = try await context.encoded(picture, over: blank)
                    } catch {
                        return .failure(.renderer(error, at: position))
                    }
                    frame = .raster(raster)
                    if let key, let bytes = form.bytes(raster) {
                        do throws(File.Cache.Error) {
                            try await frames.store?.cache.keep(bytes, for: key, on: pool)
                        } catch {}
                    }
                }
                return .success(frame)
            }

            /// A picture claimed in one turn: drawn, being drawn, which this frame waits for, or this frame's to draw.
            func claim(_ picture: Hash.Once<Picture>) async -> Claim {
                switch recent[picture] {
                case .drawn(let frame):
                    return .drawn(.success(frame))

                case .drawing(var waiting):
                    return .drawn(
                        await withCheckedContinuation { continuation in
                            waiting.append(continuation)
                            recent[picture] = .drawing(waiting)
                        }
                    )

                case nil:
                    recent[picture] = .drawing([])
                    return .owner
                }
            }

            /// The frame of a picture this frame claimed, or why it could not be made: the frames waiting for it are
            /// given it, and a frame made is kept among the last few drawn.
            func finished(_ picture: Hash.Once<Picture>, _ frame: Drawn) {
                guard case .drawing(let waiting) = recent[picture] else { return }
                if case .success(let frame) = frame {
                    recent[picture] = .drawn(frame)
                    order.append(picture)
                    while order.count > Self.recently { recent[order.removeFirst()] = nil }
                } else {
                    recent[picture] = nil
                }
                for continuation in waiting { continuation.resume(returning: frame) }
            }

            /// How many of the pictures drawn last are kept.
            static var recently: Int { 4 }

            /// Keeps a buffer's frame in the store, on a task of its own.
            func keep(
                _ buffer: CVReadOnlyPixelBuffer,
                as form: Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>,
                for key: File.Cache.Key,
                in store: Picture.Store
            ) {
                let (width, height) = (Int(clamping: frames.width), Int(clamping: frames.height))
                let pool = pool
                keeping.append(Task(priority: .utility) { await Self.kept(buffer, width: width, height: height, as: form, for: key, in: store, on: pool) })
            }

            @concurrent
            static func kept(
                _ buffer: CVReadOnlyPixelBuffer,
                width: Int,
                height: Int,
                as form: Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>,
                for key: File.Cache.Key,
                in store: Picture.Store,
                on pool: Kernel.Thread.Pool
            ) async {
                guard let raster = raster(of: buffer, width: width, height: height), let bytes = form.bytes(raster) else { return }
                do throws(File.Cache.Error) {
                    try await store.cache.keep(bytes, for: key, on: pool)
                } catch {}
            }

            /// A texture over a pixel buffer's own memory, for the GPU to write, or nil where the buffer has no
            /// IOSurface or Metal cannot make one over it.
            static func texture<Device: MTLDevice>(
                over buffer: CVReadOnlyPixelBuffer,
                width: Int,
                height: Int,
                on device: Device
            ) -> (any MTLTexture)? {
                let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
                descriptor.usage = [.shaderWrite]
                descriptor.storageMode = .shared
                var texture: (any MTLTexture)?
                buffer.withUnsafeBackingIOSurfaceIfPresent { surface in
                    texture = device.makeTexture(descriptor: descriptor, iosurface: surface, plane: 0)
                }
                return texture
            }
        }

        extension Motion.Hosting.Picture.Frames.Buffers {
            /// The encoded pixels a pixel buffer of 8-bit BGRA holds, read back by the CPU, or nil where its memory
            /// cannot be read or is not that size.
            static func raster(of buffer: CVReadOnlyPixelBuffer, width: Int, height: Int) -> Raster<Pixel.BGRA>? {
                buffer.withUnsafeBuffer { (pixels: CVPixelBuffer) -> Raster<Pixel.BGRA>? in
                    guard CVPixelBufferGetWidth(pixels) == width, CVPixelBufferGetHeight(pixels) == height,
                        CVPixelBufferLockBaseAddress(pixels, .readOnly) == kCVReturnSuccess
                    else { return nil }
                    defer { CVPixelBufferUnlockBaseAddress(pixels, .readOnly) }
                    guard let base = unsafe CVPixelBufferGetBaseAddress(pixels) else { return nil }
                    let stride = CVPixelBufferGetBytesPerRow(pixels)
                    let row = width * 4
                    let source = unsafe UnsafeRawBufferPointer(start: base, count: stride * height)
                    var bytes = [UInt8](repeating: 0, count: row * height)
                    bytes.withUnsafeMutableBytes { target in
                        (0..<height).forEach { line in
                            let from = line * stride
                            unsafe UnsafeMutableRawBufferPointer(rebasing: target[(line * row)..<((line + 1) * row)])
                                .copyMemory(from: UnsafeRawBufferPointer(rebasing: source[from..<(from + row)]))
                        }
                    }
                    do throws(Pixel.BGRA.Error) {
                        return try Raster(width: Cardinal(UInt(width)), height: Cardinal(UInt(height)), bytes: bytes.span.bytes)
                    } catch {
                        return nil
                    }
                }
            }
        }
    #endif
#endif

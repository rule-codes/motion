#if Metal && canImport(Metal) && canImport(AVFoundation)
    import File_Cache
    import Hash
    import Metal
    import Picture_Store
    import Thread
    public import Motion
    public import Motion_AVFoundation
    public import Motion_Picture
    public import Picture
    public import Picture_Metal

    extension Motion.Hosting.Picture.Frames {
        public actor Buffers {
            let contexts: [Picture.Renderer.Metal.Owner]
            let frames: Motion.Hosting.Picture.Frames
            let count: Int
            let ahead: Int
            var started: [Int: Task<Drawn, Never>] = [:]
            var next: Int = 0
            var last: (place: Int, frame: Drawn)?
            var asked: Int = 0
            var recent: [Hash.Once<Picture>: Recent] = [:]
            var order: [Hash.Once<Picture>] = []
            var keeping: [Task<Void, Never>] = []

            let pool = Thread::Thread.Pool.shared

            init(contexts: [Picture.Renderer.Metal.Owner], frames: Motion.Hosting.Picture.Frames, count: Int, ahead: Int) {
                self.contexts = contexts
                self.frames = frames
                self.count = count
                self.ahead = ahead
            }

            isolated deinit {
                for task in started.values { task.cancel() }
            }
        }

        public func buffers(through contexts: [Picture.Renderer.Metal.Owner], first count: Cardinal, ahead: Cardinal? = nil) -> Buffers? {
            guard !contexts.isEmpty else { return nil }
            return Buffers(
                contexts: contexts,
                frames: self,
                count: Int(clamping: count),
                ahead: Swift.max(Int(clamping: ahead ?? Cardinal(UInt(2 * Int(clamping: workers)))), 1)
            )
        }
    }

    extension Motion.Hosting.Picture.Frames.Buffers {
        typealias Drawn = Result<Motion.Encoding.Frame, Motion.Hosting.Picture.Frames.Error>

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
            asked += 1
            let turn = asked
            let frame = await task.value
            hold(frame, at: place, turn: turn)
            await settled()
            return try frame.get()
        }

        func settled() async {
            while keeping.count > ahead { await keeping.removeFirst().value }
        }

        func hold(_ frame: Drawn, at place: Int, turn: Int) {
            guard turn == asked else { return }
            last = (place, frame)
        }

        public func kept() async {
            while let task = keeping.popLast() { await task.value }
        }

        func start(_ place: Int) -> Task<Drawn, Never> {
            Task { await drawn(at: Ordinal(UInt(place))) }
        }

        @concurrent
        func drawn(at position: Ordinal) async -> Drawn {
            let context = contexts[Int(bitPattern: position) % contexts.count]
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
            let frame = await made(picture, at: position, through: context)
            await finished(shown, frame)
            return frame
        }

        @concurrent
        func made(_ picture: Picture, at position: Ordinal, through context: Picture.Renderer.Metal.Owner) async -> Drawn {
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
                frame = buffer
                if let key, let store = frames.store {
                    await keep(buffer, as: form, for: key, in: store)
                }
            } else {
                let raster: Raster<Pixel.BGRA>
                do throws(Picture.Renderer.Error) {
                    let blank = try Raster<Picture.Pixel>(width: frames.width, height: frames.height, over: frames.background.pixel)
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

        func claim(_ picture: Hash.Once<Picture>) async -> Claim {
            switch recent[picture] {
            case .drawn(let frame):
                return .drawn(.success(frame))

            case nil:
                recent[picture] = .drawing([])
                return .owner

            case .drawing(var waiting):
                return .drawn(
                    await withCheckedContinuation { continuation in
                        waiting.append(continuation)
                        recent[picture] = .drawing(waiting)
                    }
                )
            }
        }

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

        static var recently: Int { 4 }

        func keep(
            _ buffer: Motion.Encoding.Frame,
            as form: Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>,
            for key: File.Cache.Key,
            in store: Picture.Store
        ) {
            let (width, height) = (frames.width, frames.height)
            let pool = pool
            keeping.append(Self.keeping { await Self.kept(buffer, width: width, height: height, as: form, for: key, in: store, on: pool) })
        }

        static let keepers = Thread::Thread.Executor.Sharded()

        static func keeping(_ operation: sending @escaping @isolated(any) () async -> Void) -> Task<Void, Never> {
            Task(executorPreference: keepers.next(), priority: .utility, operation: operation)
        }

        @concurrent
        static func kept(
            _ buffer: Motion.Encoding.Frame,
            width: Cardinal,
            height: Cardinal,
            as form: Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>,
            for key: File.Cache.Key,
            in store: Picture.Store,
            on pool: Thread::Thread.Pool
        ) async {
            guard let raster = buffer.raster(width: width, height: height), let bytes = form.bytes(raster) else { return }
            do throws(File.Cache.Error) {
                try await store.cache.keep(bytes, for: key, on: pool)
            } catch {}
        }

        static func texture<Device: MTLDevice>(
            over buffer: Motion.Encoding.Frame,
            width: Int,
            height: Int,
            on device: Device
        ) -> (any MTLTexture)? {
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
            descriptor.usage = [.shaderWrite]
            descriptor.storageMode = .shared
            return buffer.surface { surface in
                device.makeTexture(descriptor: descriptor, iosurface: surface, plane: 0)
            }.flatMap(\.self)
        }
    }
#endif

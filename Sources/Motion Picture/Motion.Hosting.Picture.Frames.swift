#if Picture
    import NIST_FIPS_180
    import Hash
    public import Motion
    public import Picture
    import Picture_CPU
    public import Picture_Drawing
    public import Picture_Store
    public import Pixel
    public import File_Cache
    import Thread

    extension Motion.Hosting.Picture {
        public struct Frames: Sendable {
            public var width: Cardinal
            public var height: Cardinal
            public var background: Picture::Picture.Color
            public var picture: @Sendable (Ordinal, Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture

            public var store: Picture::Picture.Store?

            public var drawing: Picture::Picture.Drawing

            public let workers: Cardinal

            public init(
                width: Cardinal,
                height: Cardinal,
                over background: Picture::Picture.Color = .black,
                workers: Cardinal? = nil,
                store: Picture::Picture.Store? = nil,
                drawing: Picture::Picture.Drawing? = nil,
                keeping picture: @escaping @Sendable (Ordinal, Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture
            ) {
                self.width = width
                self.height = height
                self.background = background
                self.picture = picture
                self.store = store
                self.drawing = drawing ?? .cpu
                self.workers = Swift.max(workers ?? Cardinal(Int(CPU.Logical.count).magnitude), 1)
            }

            public init(
                width: Cardinal,
                height: Cardinal,
                over background: Picture::Picture.Color = .black,
                workers: Cardinal? = nil,
                store: Picture::Picture.Store? = nil,
                drawing: Picture::Picture.Drawing? = nil,
                picture: @escaping @Sendable (Ordinal) throws(Typesetting.Error) -> Picture::Picture
            ) {
                self.init(
                    width: width,
                    height: height,
                    over: background,
                    workers: workers,
                    store: store,
                    drawing: drawing,
                    keeping: { position, _ throws(Typesetting.Error) in
                        try picture(position)
                    }
                )
            }
        }
    }

    extension Motion.Hosting.Picture.Frames {
        public func drawn<Frame: Sendable>(
            _ positions: [Ordinal],
            as frame: @escaping @Sendable (_ position: Ordinal, _ raster: Raster<Picture::Picture.Pixel>) -> Frame
        ) async throws(Error) -> [Frame] {
            try await drawn(positions, as: Form(frame))
        }

        public func drawn<Frame: Sendable>(_ positions: [Ordinal], as form: Form<Frame>) async throws(Error) -> [Frame] {
            try await drawn(positions, as: form, recent: Recent())
        }

        func drawn<Frame: Sendable>(_ positions: [Ordinal], as form: Form<Frame>, recent: Recent) async throws(Error) -> [Frame] {
            let frames = self
            let run = await recent.run()
            let limit = Int(clamping: workers.add.saturating(workers))
            let made: Result<[Frame?], Self.Error> = await withTaskGroup(of: Result<[(place: Int, frame: Frame)], Self.Error>.self) { group in
                var all = [Frame?](repeating: nil, count: positions.count)
                var started = 0
                func start() {
                    let place = started
                    guard let position = positions.dropFirst(Swift.max(place, 0)).first else { return }
                    started &+= 1
                    group.addTask { await frames.one(at: place, of: position, as: form, recent: recent, run: run) }
                }
                for _ in positions.prefix(Swift.max(limit, 0)) { start() }
                while let result = await group.next() {
                    switch result {
                    case .success(let made):
                        for (place, frame) in made where place >= 0 && place < all.count { all[place] = frame }
                        start()

                    case .failure(let error):
                        group.cancelAll()
                        return .failure(error)
                    }
                }
                return .success(all)
            }
            switch made {
            case .success(let all): return all.compactMap { $0 }
            case .failure(let error): throw error
            }
        }

        func made(at position: Ordinal) async throws(Error) -> Picture::Picture {
            do throws(Typesetting.Error) {
                return try await drawing.make(Picture::Picture.Making { [picture] kept throws(Typesetting.Error) in try picture(position, kept) })
            } catch {
                throw .building(error, at: position)
            }
        }

        @concurrent
        func one<Frame: Sendable>(
            at place: Int,
            of position: Ordinal,
            as form: Form<Frame>,
            recent: Recent,
            run: Int
        ) async -> Result<[(place: Int, frame: Frame)], Self.Error> {
            let ground = background.pixel
            let shown: Picture::Picture
            do throws(Error) {
                shown = try await made(at: position)
            } catch {
                return .failure(error)
            }
            let key = store.flatMap { store in
                form.name.flatMap { name in store.key(shown, width: width, height: height, over: ground, form: name(position)) }
            }
            if let key, let bytes = await store?.cache.bytes(for: key, on: .shared), let kept = form.frame(bytes) {
                return .success([(place, kept)])
            }
            let store = self.store
            func make(_ waiting: Recent.Waiting, _ drawn: Picture::Picture.Drawing.Pixels) async -> (place: Int, frame: Frame) {
                let made: Frame
                switch drawn {
                case .working(let raster): made = form.make(waiting.position, raster)

                case .encoded(let raster):
                    made = form.encoded.map { $0(waiting.position, raster) } ?? form.make(waiting.position, raster.map { Picture::Picture.Pixel($0) })
                }
                if let key = waiting.key, let bytes = form.bytes(made) {
                    do throws(File.Cache.Error) {
                        try await store?.cache.keep(bytes, for: key, on: .shared)
                    } catch {}
                }
                return (waiting.place, made)
            }
            let waiting = Recent.Waiting(run: run, place: place, position: position, key: key)
            let held = Hash.Once(shown)
            switch await recent.claim(held, waiting) {
            case .drawn(let raster): return .success([await make(waiting, raster)])
            case .left: return .success([])
            case .owner: break
            }
            let raster: Picture::Picture.Drawing.Pixels
            do throws(Picture::Picture.Renderer.Error) {
                raster = try await drawing.draw(shown, width: width, height: height, over: ground, as: form.encoded == nil ? .working : .encoded).pixels
            } catch {
                await recent.failed(held, run: run)
                return .failure(.renderer(error, at: position))
            }
            let left = await recent.drawn(held, raster, run: run)
            var made = [await make(waiting, raster)]
            for other in left { made.append(await make(other, raster)) }
            return .success(made)
        }

        public func key<Frame: Sendable>(of positions: [Ordinal], as form: Form<Frame>) async throws(Error) -> File.Cache.Key? {
            guard let store, let name = form.name else { return nil }
            let frames = self
            let ground = background.pixel
            let keys = await withTaskGroup(of: (Int, Result<File.Cache.Key?, Self.Error>).self) { group in
                for (place, position) in positions.enumerated() {
                    group.addTask { (place, await frames.key(at: position, store, over: ground, form: name(position))) }
                }
                return await group.reduce(into: []) { $0.append($1) }.sorted { $0.0 < $1.0 }
            }
            var hasher = NIST.FIPS.`180`.SHA256.Hasher()
            for (_, key) in keys {
                switch key {
                case .success(let key?): hasher.update([Byte](utf8: key.hex))
                case .success(nil): return nil
                case .failure(let error): throw error
                }
            }
            return File.Cache.Key(digest: hasher.finalize())
        }

        @concurrent
        func key(
            at position: Ordinal,
            _ store: Picture::Picture.Store,
            over ground: Picture::Picture.Pixel,
            form: Swift.String
        ) async -> Result<File.Cache.Key?, Self.Error> {
            do throws(Error) {
                return .success(store.key(try await made(at: position), width: width, height: height, over: ground, form: form))
            } catch {
                return .failure(error)
            }
        }

        public func rasters(_ positions: [Ordinal]) async throws(Error) -> [Raster<Pixel::Pixel.BGRA>] {
            try await drawn(positions, as: .deflated)
        }

        public func sheet(
            _ positions: [Ordinal],
            columns: Cardinal,
            gap: Cardinal = .zero,
            fill: Picture::Picture.Color = .black
        ) async throws(Error) -> Raster<Picture::Picture.Pixel> {
            let across = Swift.max(columns, 1)
            let (small, short) = tile(columns: across)
            let tiles = try await drawn(positions, as: .working("tile \(small)x\(short) box") { raster in Self.shrunk(raster, width: small, height: short) ?? .empty })
            do throws(Raster<Picture::Picture.Pixel>.Error) {
                return try Raster(tiling: tiles, columns: across, gap: gap, fill: fill.pixel)
            } catch {
                throw .sheet(error)
            }
        }

        public func tile(columns: Cardinal) -> (width: Cardinal, height: Cardinal) {
            let across = Swift.max(UInt(columns), 1)
            return (Cardinal(UInt(width) / across), Cardinal(UInt(height) / across))
        }

        public static func shrunk(_ raster: Raster<Picture::Picture.Pixel>, width: Cardinal, height: Cardinal) -> Raster<Picture::Picture.Pixel>? {
            raster.resampled(width: width, height: height, .box) { (from: Picture::Picture.Pixel, to: Picture::Picture.Pixel, parameter: Float) in
                from.interpolated(to: to, at: parameter)
            }
        }

        public func feed<Frame: Sendable>(
            first count: Cardinal,
            ahead: Cardinal? = nil,
            as frame: @escaping @Sendable (_ position: Ordinal, _ raster: Raster<Picture::Picture.Pixel>) -> Frame
        ) -> Feed<Frame> {
            feed(first: count, ahead: ahead, as: Form(frame))
        }

        public func feed<Frame: Sendable>(first count: Cardinal, ahead: Cardinal? = nil, as form: Form<Frame>) -> Feed<Frame> {
            let pair = workers.add.saturating(workers)
            return Feed(self, count: count, ahead: Swift.max(ahead ?? pair.add.saturating(pair), 1), form)
        }

        public func feed(first count: Cardinal, ahead: Cardinal? = nil) -> Feed<Raster<Pixel::Pixel.BGRA>> {
            feed(first: count, ahead: ahead, as: .deflated)
        }
    }
#endif

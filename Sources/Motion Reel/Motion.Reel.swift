#if Timeline
    public import File_Cache
    public import Motion
    public import Motion_Picture
    public import Picture
    public import Picture_Drawing
    public import Picture_PNG
    public import Picture_Store

    extension Motion {
        public struct Reel<Key: Hashable & Sendable>: Sendable {
            public let format: Motion.Format
            public let background: Picture::Picture.Color
            public let parts: [Part]
            public let layers: [Layer]

            public let scale: Double

            public init(
                _ format: Motion.Format,
                over background: Picture::Picture.Color = .black,
                parts: [Part],
                layers: [Layer] = []
            ) {
                self.format = format
                self.background = background
                self.parts = parts
                self.layers = layers
                self.scale = 1
            }

            init(_ reel: Self, width: Cardinal, height: Cardinal, layers: [Layer], scale: Double) {
                self.format = Motion.Format(width: width, height: height, rate: reel.format.rate)
                self.background = reel.background
                self.parts = reel.parts
                self.layers = layers
                self.scale = scale
            }
        }
    }

    extension Motion.Reel {
        public func scaled(by factor: Double) -> Self {
            guard factor > 0, factor.isFinite, factor != 1 else { return self }
            func side(_ length: Cardinal) -> Cardinal {
                guard length > .zero else { return .zero }
                return Cardinal(UInt(exactly: Swift.max((Double(UInt(length)) * factor).rounded(.toNearestOrAwayFromZero), 1)) ?? .max)
            }
            return Self(self, width: side(format.width), height: side(format.height), layers: layers, scale: scale * factor)
        }

        func scaled(_ picture: Picture::Picture) -> Picture::Picture {
            guard scale != 1 else { return picture }
            return [.group(Picture::Picture.Group(picture.drafted(at: scale), transform: .scale(scale, about: Picture::Picture.Plane.Point<2>([0.0, 0.0]))))]
        }
    }

    extension Motion.Reel {
        public var frames: Cardinal {
            get throws(Cardinal.Error) {
                var frames = Cardinal.zero
                for part in parts { frames = try frames.add.exact(part.frames) }
                return frames
            }
        }

        var length: Cardinal {
            parts.reduce(Cardinal.zero) { $0.add.saturating($1.frames) }
        }

        public func place(of position: Ordinal) -> Place? {
            shown(at: position)?.place
        }

        func shown(at position: Ordinal) -> (place: Place, part: Part)? {
            var frame = UInt(Cardinal(position))
            for (index, part) in parts.enumerated() {
                let (rest, before) = frame.subtractingReportingOverflow(UInt(part.frames))
                if before { return (Place(part: Ordinal(index.magnitude), key: part.key, frame: Ordinal(frame)), part) }
                frame = rest
            }
            return nil
        }

        public func positions(of keys: [Key]? = nil) -> [Ordinal] {
            guard let keys else { return (0..<UInt(length)).map { Ordinal($0) } }
            var positions: [Ordinal] = []
            for key in keys {
                var start = Cardinal.zero
                for part in parts {
                    let end = start.add.saturating(part.frames)
                    if part.key == key {
                        positions += stride(from: UInt(start), to: UInt(end), by: 1).map { Ordinal($0) }
                    }
                    start = end
                }
            }
            return positions
        }

        public func instants(_ instants: [Rational], of keys: [Key]?) -> [Rational] {
            guard keys != nil else { return instants }
            let positions = positions(of: keys)
            return instants.map { instant in
                let index = format.rate.index(at: instant)
                guard let place = index.exactly(UInt.self), let position = position(of: Ordinal(place), among: positions) else { return instant }
                return instant - format.rate.start(of: index) + format.rate.start(of: Integer(UInt64(position)))
            }
        }

        public func positions(during span: Range<Rational>) -> [Ordinal] {
            let first = Swift.max(format.rate.started(before: span.lowerBound - format.rate.period * .half), .zero)
            let end = Swift.min(format.rate.started(before: span.upperBound - format.rate.period * .half), Integer(UInt(length)))
            guard let low = first.exactly(UInt.self), let high = end.exactly(UInt.self) else { return [] }
            return stride(from: low, to: high, by: 1).map { Ordinal($0) }
        }

        public func positions(ofLayer key: Key) -> [Ordinal] {
            Swift.Array(Set(layers.filter { $0.key == key }.flatMap { positions(during: $0.lifetime) })).sorted()
        }

        public func layered(_ keys: [Key]) -> Self {
            Self(self, width: format.width, height: format.height, layers: layers.filter { keys.contains($0.key) }, scale: scale)
        }

        public func picture(at position: Ordinal, keeping kept: Picture::Picture.Kept = Picture::Picture.Kept()) throws(Error) -> Picture::Picture {
            guard let (place, part) = shown(at: position) else { return .empty }
            do throws(Typesetting.Error) {
                return try picture(at: position, in: part, frame: place.frame, keeping: kept)
            } catch {
                throw .building(key(failing: position, in: part, keeping: kept), error)
            }
        }

        func picture(at position: Ordinal, in part: Part, frame local: Ordinal, keeping kept: Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture {
            var picture = try part.drawing.picture(Frame(position: local, time: format.rate.centre(of: Integer(UInt64(local)))), keeping: kept)
            let time = format.rate.centre(of: Integer(UInt64(position)))
            let frame = Frame(position: position, time: time)
            for layer in layers where layer.alive(at: time) {
                picture.elements.append(contentsOf: try layer.drawing.picture(frame, keeping: kept).elements)
            }
            return scaled(picture)
        }

        func key(failing position: Ordinal, in part: Part, keeping kept: Picture::Picture.Kept) -> Key {
            guard !part.drawing.failed(in: kept) else { return part.key }
            let time = format.rate.centre(of: Integer(UInt64(position)))
            return layers.first { $0.alive(at: time) && $0.drawing.failed(in: kept) }?.key ?? part.key
        }

        public func hosting(
            _ keys: [Key]? = nil,
            workers: Cardinal? = nil,
            store: Picture::Picture.Store? = nil,
            drawing: Picture::Picture.Drawing? = nil
        ) -> Motion.Hosting.Picture.Frames {
            hosting(at: keys.map { positions(of: $0) }, workers: workers, store: store, drawing: drawing)
        }

        public func hosting(
            at chosen: [Ordinal]?,
            workers: Cardinal? = nil,
            store: Picture::Picture.Store? = nil,
            drawing: Picture::Picture.Drawing? = nil
        ) -> Motion.Hosting.Picture.Frames {
            let reel = self
            return Motion.Hosting.Picture.Frames(
                width: format.width,
                height: format.height,
                over: background,
                workers: workers,
                store: store,
                drawing: drawing
            ) { position, kept throws(Typesetting.Error) in
                guard let shown = reel.position(of: position, among: chosen), let (place, part) = reel.shown(at: shown) else { return .empty }
                return try reel.picture(at: shown, in: part, frame: place.frame, keeping: kept)
            }
        }

        func position(of position: Ordinal, among chosen: [Ordinal]?) -> Ordinal? {
            guard let chosen else { return position }
            guard let place = Int(exactly: position) else { return nil }
            return chosen.dropFirst(Swift.max(place, 0)).first
        }

        public func failure(_ error: Motion.Hosting.Picture.Frames.Error, of keys: [Key]? = nil) -> Motion.Reel<Key>.Error {
            failure(error, at: keys.map { positions(of: $0) })
        }

        public func failure(_ error: Motion.Hosting.Picture.Frames.Error, at chosen: [Ordinal]?) -> Motion.Reel<Key>.Error {
            guard case .building(let failure, at: let position) = error,
                let shown = self.position(of: position, among: chosen),
                let part = self.shown(at: shown)?.part
            else { return .frames(error) }
            return .building(key(failing: shown, in: part, keeping: Picture::Picture.Kept()), failure)
        }
    }

    extension Motion.Reel {
        public func prints(
            _ proof: Proof,
            of keys: [Key]? = nil,
            workers: Cardinal? = nil,
            store: Picture::Picture.Store? = nil,
            drawing answer: Picture::Picture.Drawing? = nil
        ) async throws(Error) -> Prints {
            let count = keys.map { Cardinal(positions(of: $0).count.magnitude) } ?? length
            let asked = proof.sheets.flatMap(\.frames) + proof.stills
            if let beyond = asked.first(where: { $0 >= count }) { throw .outside(beyond) }
            let drawing = hosting(keys, workers: workers, store: store, drawing: answer)
            var sizes: [Ordinal: Set<Cardinal>] = [:]
            for sheet in proof.sheets {
                for frame in sheet.frames { sizes[frame, default: []].insert(Swift.max(sheet.columns, 1)) }
            }
            let columns = sizes
            let stills = Set(proof.stills)
            let wanted = Set(asked).sorted()
            let drawn: [Tile]
            do throws(Motion.Hosting.Picture.Frames.Error) {
                drawn = try await drawing.drawn(wanted, as: Tile.form(columns: columns, stills: stills, of: drawing))
            } catch {
                throw failure(error, of: keys)
            }
            let tile = zip(wanted, drawn).reduce(into: [Ordinal: Tile]()) { $0[$1.0] = $1.1 }
            var sheets: [Swift.String: [Byte]] = [:]
            for sheet in proof.sheets {
                let across = Swift.max(sheet.columns, 1)
                let tiles = sheet.frames.compactMap { tile[$0]?.small[across] }
                let raster: Raster<Picture::Picture.Pixel>
                do throws(Raster<Picture::Picture.Pixel>.Error) {
                    raster = try Raster(tiling: tiles, columns: across, gap: sheet.gap, fill: sheet.fill.pixel)
                } catch {
                    throw .sheet(error)
                }
                do throws(W3C.PNG.Image.Error) {
                    sheets[sheet.name] = try Motion.Hosting.Picture.Frames.png(raster)
                } catch {
                    throw .png(error)
                }
            }
            var printed: [Ordinal: [Byte]] = [:]
            for (position, tile) in zip(wanted, drawn) {
                switch tile.still {
                case .success(let bytes): printed[position] = bytes
                case .failure(let error): throw .png(error)
                case nil: continue
                }
            }
            let names = proof.pictures.keys.sorted()
            let pictures = proof.pictures.sorted { $0.key < $1.key }.map(\.value)
            let reel = self
            let alone = Motion.Hosting.Picture.Frames(
                width: format.width,
                height: format.height,
                over: background,
                workers: workers,
                store: store,
                drawing: answer
            ) { position, _ in reel.scaled(Picture::Picture(pictures.dropFirst(Swift.max(Int(clamping: Cardinal(position)), 0)).prefix(1).flatMap(\.elements))) }
            let made: [Result<[Byte], W3C.PNG.Image.Error>]
            do throws(Motion.Hosting.Picture.Frames.Error) {
                made = try await alone.drawn(names.indices.map { Ordinal($0.magnitude) }, as: .png)
            } catch {
                throw .frames(error)
            }
            var drawnAlone: [Swift.String: [Byte]] = [:]
            for (name, result) in zip(names, made) {
                switch result {
                case .success(let bytes): drawnAlone[name] = bytes
                case .failure(let error): throw .png(error)
                }
            }
            return Prints(sheets: sheets, stills: printed, pictures: drawnAlone)
        }

        public func sequence(
            _ keys: [Key]? = nil,
            ahead: Cardinal? = nil,
            workers: Cardinal? = nil,
            store: Picture::Picture.Store? = nil,
            drawing: Picture::Picture.Drawing? = nil
        ) -> Motion.Hosting.Picture.Frames.Feed<Result<[Byte], W3C.PNG.Image.Error>> {
            let count = Cardinal(positions(of: keys).count.magnitude)
            return hosting(keys, workers: workers, store: store, drawing: drawing).feed(first: count, ahead: ahead, as: .png)
        }

        public func movie(
            _ keys: [Key]? = nil,
            ahead: Cardinal? = nil,
            workers: Cardinal? = nil,
            store: Picture::Picture.Store? = nil,
            drawing answer: Picture::Picture.Drawing? = nil
        ) -> (frames: Cardinal, feed: Motion.Hosting.Picture.Frames.Feed<Raster<Pixel.BGRA>>) {
            let count = Cardinal(positions(of: keys).count.magnitude)
            return (count, hosting(keys, workers: workers, store: store, drawing: answer).feed(first: count, ahead: ahead))
        }

        public func held(every step: Cardinal, of keys: [Key]? = nil, within window: [Ordinal]? = nil) -> (positions: [Ordinal], places: [Int]) {
            let stride = Swift.max(UInt(step), 1)
            var (drawn, places): ([Ordinal], [Int]) = ([], [])
            let all = positions(of: keys)
            let chosen = window.map { window in Swift.Array(Set(window)).sorted().compactMap { self.position(of: $0, among: all) } } ?? all
            for (position, frame) in chosen.compactMap({ position in place(of: position).map { (position, $0.frame) } }) {
                let held = position.retreat.saturating(by: Cardinal(UInt(Cardinal(frame)) % stride))
                if drawn.last == held, let last = places.last {
                    places.append(last)
                } else {
                    places.append(drawn.count)
                    drawn.append(held)
                }
            }
            return (drawn, places)
        }

        public func rate(every step: Cardinal) throws(Motion.Take.Error) -> Rate {
            do throws(Rate.Error) {
                return try Rate(format.rate.frequency.numerator, per: format.rate.frequency.denominator * Integer(Swift.max(UInt(step), 1)))
            } catch {
                throw .rate
            }
        }

        public func take(
            of keys: [Key]? = nil,
            every step: Cardinal = 1,
            workers: Cardinal? = nil,
            store: Picture::Picture.Store? = nil,
            drawing answer: Picture::Picture.Drawing? = nil
        ) async throws(Motion.Reel<Key>.Error) -> Motion.Take {
            let (positions, _) = held(every: step, of: keys)
            let frames = hosting(at: positions, workers: workers, store: store, drawing: answer)
            let drawn: [Motion.Take.Frame]
            do throws(Motion.Hosting.Picture.Frames.Error) {
                drawn = try await frames.drawn(positions.indices.map { Ordinal($0.magnitude) }, as: .take)
            } catch {
                throw failure(error, at: positions)
            }
            do throws(Motion.Take.Error) {
                return try Motion.Take(drawn, rate: try rate(every: step))
            } catch {
                throw .take(error)
            }
        }

        public func key(
            of keys: [Key]? = nil,
            every step: Cardinal = 1,
            store: Picture::Picture.Store
        ) async throws(Motion.Reel<Key>.Error) -> File.Cache.Key? {
            let (positions, _) = held(every: step, of: keys)
            let frames = hosting(at: positions, store: store)
            do throws(Motion.Hosting.Picture.Frames.Error) {
                return try await frames.key(of: positions.indices.map { Ordinal($0.magnitude) }, as: Motion.Hosting.Picture.Frames.Form<Motion.Take.Frame>.take)
            } catch {
                throw failure(error, at: positions)
            }
        }

        public func draft(
            _ keys: [Key]? = nil,
            every step: Cardinal,
            within window: [Ordinal]? = nil,
            ahead: Cardinal? = nil,
            workers: Cardinal? = nil,
            store: Picture::Picture.Store? = nil,
            drawing answer: Picture::Picture.Drawing? = nil
        ) -> (places: [Int], feed: Motion.Hosting.Picture.Frames.Feed<Raster<Pixel.BGRA>>) {
            let (positions, places) = held(every: step, of: keys, within: window)
            let feed = hosting(at: positions, workers: workers, store: store, drawing: answer)
                .feed(first: Cardinal(positions.count.magnitude), ahead: ahead)
            return (places, feed)
        }

        public func frames(
            at instants: [Rational],
            of keys: [Key]? = nil,
            workers: Cardinal? = nil,
            store: Picture::Picture.Store? = nil,
            drawing answer: Picture::Picture.Drawing? = nil
        ) async throws(Motion.Hosting.Picture.Frames.Error) -> [Raster<Pixel.BGRA>?] {
            let count = keys.map { Cardinal(positions(of: $0).count.magnitude) } ?? length
            let places: [Ordinal?] = instants.map { instant in
                guard instant >= .zero, let index = format.rate.index(at: instant).exactly(UInt.self), Ordinal(index) < count else { return nil }
                return Ordinal(index)
            }
            let wanted = Swift.Array(Set(places.compactMap { $0 })).sorted()
            let drawn = try await hosting(keys, workers: workers, store: store, drawing: answer).rasters(wanted)
            let shown = zip(wanted, drawn).reduce(into: [Ordinal: Raster<Pixel.BGRA>]()) { $0[$1.0] = $1.1 }
            return places.map { place in place.flatMap { shown[$0] } }
        }

    }
#endif

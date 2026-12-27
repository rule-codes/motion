#if Timeline
    public import File_Cache
    public import Motion
    public import Motion_Picture
    public import Picture
    public import Picture_Drawing
    public import Picture_PNG
    public import Picture_Store
    public import Timeline

    extension Motion {
        public struct Reel<Key: Hashable & Sendable>: Sendable {
            public let format: Motion.Format
            public let background: Picture::Picture.Color
            public let parts: [Part]
            public let layers: [Layer]

            public let scale: Double

            let stack: Timeline.Stack<Int>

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
                self.stack = Self.sequence(parts, at: format.rate)
            }

            init(_ reel: Self, width: Cardinal, height: Cardinal, layers: [Layer], scale: Double) {
                self.format = Motion.Format(width: width, height: height, rate: reel.format.rate)
                self.background = reel.background
                self.parts = reel.parts
                self.layers = layers
                self.scale = scale
                self.stack = reel.stack
            }
        }
    }

    extension Motion.Reel {
        public func scaled(by factor: Double) -> Self {
            guard factor > 0, factor.isFinite, factor != 1 else { return self }
            func side(_ length: Cardinal) -> Cardinal {
                guard length > .zero else { return .zero }
                return Cardinal(UInt(Swift.max((Double(Int(clamping: length)) * factor).rounded(.toNearestOrAwayFromZero), 1)))
            }
            return Self(self, width: side(format.width), height: side(format.height), layers: layers, scale: scale * factor)
        }

        func scaled(_ picture: Picture::Picture) -> Picture::Picture {
            guard scale != 1 else { return picture }
            return [.group(Picture::Picture.Group(picture.drafted(at: scale), transform: .scale(scale, about: Picture::Picture.Plane.Point<2>([0.0, 0.0]))))]
        }
    }

    extension Motion.Reel {
        static func sequence(_ parts: [Part], at rate: Rate) -> Timeline.Stack<Int> {
            let shown = parts.indices.filter { parts[$0].frames > .zero }.map { index in
                (content: index, duration: rate.start(of: Integer(Int(clamping: parts[index].frames))))
            }
            do throws(Timeline.Stack<Int>.Error) {
                return try Timeline.Stack.sequence(shown)
            } catch {
                preconditionFailure("parts of at least one frame last longer than no overlap")
            }
        }

        public var frames: Cardinal {
            get throws(Cardinal.Error) {
                var frames = Cardinal.zero
                for part in parts { frames = try frames.add.exact(part.frames) }
                return frames
            }
        }

        var length: Int {
            Int(clamping: parts.reduce(Cardinal.zero) { $0.add.saturating($1.frames) })
        }

        public func place(of position: Ordinal) -> Place? {
            let time = format.rate.centre(of: Integer(Int(bitPattern: position)))
            guard let moment = stack.alive(at: time).first,
                let local = format.rate.index(at: moment.age).exactly(UInt.self)
            else { return nil }
            return Place(part: Ordinal(UInt(moment.content)), key: parts[moment.content].key, frame: Ordinal(local))
        }

        public func positions(of keys: [Key]? = nil) -> [Ordinal] {
            guard let keys else { return (0..<length).map { Ordinal(UInt($0)) } }
            var positions: [Ordinal] = []
            for key in keys {
                var start = 0
                for part in parts {
                    let end = start + Int(clamping: part.frames)
                    if part.key == key {
                        for position in start..<end { positions.append(Ordinal(UInt(position))) }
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
                guard let place = index.exactly(Int.self), positions.indices.contains(place) else { return instant }
                return instant - format.rate.start(of: index) + format.rate.start(of: Integer(Int(bitPattern: positions[place])))
            }
        }

        public func positions(during span: Range<Rational>) -> [Ordinal] {
            let first = Swift.max(format.rate.started(before: span.lowerBound - format.rate.period * .half), .zero)
            let end = Swift.min(format.rate.started(before: span.upperBound - format.rate.period * .half), Integer(length))
            guard first < end, let low = first.exactly(UInt.self), let high = end.exactly(UInt.self) else { return [] }
            return (low..<high).map { Ordinal($0) }
        }

        public func positions(ofLayer key: Key) -> [Ordinal] {
            Swift.Array(Set(layers.filter { $0.key == key }.flatMap { positions(during: $0.lifetime) })).sorted()
        }

        public func layered(_ keys: [Key]) -> Self {
            Self(self, width: format.width, height: format.height, layers: layers.filter { keys.contains($0.key) }, scale: scale)
        }

        public func picture(at position: Ordinal, keeping kept: Picture::Picture.Kept = Picture::Picture.Kept()) throws(Error) -> Picture::Picture {
            guard let place = place(of: position) else { return .empty }
            do throws(Typesetting.Error) {
                return try picture(at: position, in: place, keeping: kept)
            } catch {
                throw .building(key(failing: position, in: place, keeping: kept), error)
            }
        }

        func picture(at position: Ordinal, in place: Place, keeping kept: Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture {
            let part = parts[Int(bitPattern: place.part)]
            var picture = try part.drawing.picture(Frame(position: place.frame, time: format.rate.centre(of: Integer(Int(bitPattern: place.frame)))), keeping: kept)
            let time = format.rate.centre(of: Integer(Int(bitPattern: position)))
            let frame = Frame(position: position, time: time)
            for layer in layers where layer.alive(at: time) {
                picture.elements.append(contentsOf: try layer.drawing.picture(frame, keeping: kept).elements)
            }
            return scaled(picture)
        }

        func key(failing position: Ordinal, in place: Place, keeping kept: Picture::Picture.Kept) -> Key {
            let part = parts[Int(bitPattern: place.part)]
            guard !part.drawing.failed(in: kept) else { return place.key }
            let time = format.rate.centre(of: Integer(Int(bitPattern: position)))
            return layers.first { $0.alive(at: time) && $0.drawing.failed(in: kept) }?.key ?? place.key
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
                guard let shown = reel.position(of: position, among: chosen), let place = reel.place(of: shown) else { return .empty }
                return try reel.picture(at: shown, in: place, keeping: kept)
            }
        }

        func position(of position: Ordinal, among chosen: [Ordinal]?) -> Ordinal? {
            guard let chosen else { return position }
            let place = Int(bitPattern: position)
            return place < chosen.count ? chosen[place] : nil
        }

        public func failure(_ error: Motion.Hosting.Picture.Frames.Error, of keys: [Key]? = nil) -> Motion.Reel<Key>.Error {
            failure(error, at: keys.map { positions(of: $0) })
        }

        public func failure(_ error: Motion.Hosting.Picture.Frames.Error, at chosen: [Ordinal]?) -> Motion.Reel<Key>.Error {
            guard case .building(let failure, at: let position) = error,
                let shown = self.position(of: position, among: chosen),
                let place = place(of: shown)
            else { return .frames(error) }
            return .building(key(failing: shown, in: place, keeping: Picture::Picture.Kept()), failure)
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
            let count = keys.map { positions(of: $0).count } ?? length
            let asked = proof.sheets.flatMap(\.frames) + proof.stills
            if let beyond = asked.first(where: { Int(bitPattern: $0) >= count }) { throw .outside(beyond) }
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
            let tile = Dictionary(uniqueKeysWithValues: zip(wanted, drawn))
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
            for still in proof.stills {
                guard let made = tile[still]?.still else { continue }
                do throws(W3C.PNG.Image.Error) {
                    printed[still] = try made.get()
                } catch {
                    throw .png(error)
                }
            }
            let names = proof.pictures.keys.sorted()
            let pictures = proof.pictures
            let reel = self
            let alone = Motion.Hosting.Picture.Frames(
                width: format.width,
                height: format.height,
                over: background,
                workers: workers,
                store: store,
                drawing: answer
            ) { position, _ in reel.scaled(pictures[names[Int(bitPattern: position)]] ?? .empty) }
            let made: [Result<[Byte], W3C.PNG.Image.Error>]
            do throws(Motion.Hosting.Picture.Frames.Error) {
                made = try await alone.drawn(names.indices.map { Ordinal(UInt($0)) }, as: .png)
            } catch {
                throw .frames(error)
            }
            var drawnAlone: [Swift.String: [Byte]] = [:]
            for (name, result) in zip(names, made) {
                do throws(W3C.PNG.Image.Error) {
                    drawnAlone[name] = try result.get()
                } catch {
                    throw .png(error)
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
            let count = Cardinal(UInt(positions(of: keys).count))
            return hosting(keys, workers: workers, store: store, drawing: drawing).feed(first: count, ahead: ahead, as: .png)
        }

        public func movie(
            _ keys: [Key]? = nil,
            ahead: Cardinal? = nil,
            workers: Cardinal? = nil,
            store: Picture::Picture.Store? = nil,
            drawing answer: Picture::Picture.Drawing? = nil
        ) -> (frames: Cardinal, feed: Motion.Hosting.Picture.Frames.Feed<Raster<Pixel.BGRA>>) {
            let count = Cardinal(UInt(positions(of: keys).count))
            return (count, hosting(keys, workers: workers, store: store, drawing: answer).feed(first: count, ahead: ahead))
        }

        public func held(every step: Cardinal, of keys: [Key]? = nil, within window: [Ordinal]? = nil) -> (positions: [Ordinal], places: [Int]) {
            let stride = Swift.max(Int(clamping: step), 1)
            var (drawn, places): ([Ordinal], [Int]) = ([], [])
            let all = positions(of: keys)
            let chosen = window.map { window in Swift.Array(Set(window)).sorted().compactMap { all.indices.contains(Int(bitPattern: $0)) ? all[Int(bitPattern: $0)] : nil } } ?? all
            for position in chosen {
                let age = place(of: position).map { Int(bitPattern: $0.frame) } ?? 0
                let at = Int(bitPattern: position)
                let held = Ordinal(UInt(at - age % stride))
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
            let held: Rational
            do throws(Rational.Error) {
                held = try format.rate.frequency.divided(by: Rational(Integer(Int(clamping: Swift.max(step, 1)))))
            } catch {
                throw .rate
            }
            do throws(Rate.Error) {
                return try Rate(held)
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
                drawn = try await frames.drawn(positions.indices.map { Ordinal(UInt($0)) }, as: .take)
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
                return try await frames.key(of: positions.indices.map { Ordinal(UInt($0)) }, as: Motion.Hosting.Picture.Frames.Form<Motion.Take.Frame>.take)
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
                .feed(first: Cardinal(UInt(positions.count)), ahead: ahead)
            return (places, feed)
        }

        public func frames(
            at instants: [Rational],
            of keys: [Key]? = nil,
            workers: Cardinal? = nil,
            store: Picture::Picture.Store? = nil,
            drawing answer: Picture::Picture.Drawing? = nil
        ) async throws(Motion.Hosting.Picture.Frames.Error) -> [Raster<Pixel.BGRA>?] {
            let count = keys.map { positions(of: $0).count } ?? length
            let places: [Ordinal?] = instants.map { instant in
                guard instant >= .zero, let index = format.rate.index(at: instant).exactly(Int.self), index < count else { return nil }
                return Ordinal(UInt(index))
            }
            let wanted = Swift.Array(Set(places.compactMap { $0 })).sorted()
            let drawn = try await hosting(keys, workers: workers, store: store, drawing: answer).rasters(wanted)
            let shown = Dictionary(uniqueKeysWithValues: zip(wanted, drawn))
            return places.map { place in place.flatMap { shown[$0] } }
        }

    }
#endif

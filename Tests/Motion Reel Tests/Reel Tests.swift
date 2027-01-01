#if Timeline
    import File_Cache
    import File_System
    import Motion
    import Motion_Reel
    import Picture
    import Picture_CPU
    import Picture_Drawing
    import Picture_PNG
    import Picture_Store
    import Synchronization
    import Test_Apple
    import Standard_Library_Extensions_Test_Support
    import Testing
    import Timeline

    @Suite(.hang, .deadline(.seconds(180)), .scratch) struct `Reel Tests` {
        typealias Tests = Drawn
        typealias Reel = Motion.Reel<String>

        static let width: Cardinal = 24
        static let height: Cardinal = 16

        static func part(_ key: String, frames: Cardinal, _ color: Picture.Color) -> Reel.Part {
            Reel.Part(key, frames: frames) { frame in
                [Tests.rectangle(1 + Double(Int(bitPattern: frame.position)) * 2, 2, 5, 6, color)]
            }
        }

        static let parts: [Reel.Part] = [
            part("a", frames: 3, Picture.Color(red: 0.8, green: 0.2, blue: 0.1)),
            part("empty", frames: 0, .white),
            part("b", frames: 5, Picture.Color(red: 0.1, green: 0.6, blue: 0.3)),
            part("a", frames: 2, Picture.Color(red: 0.2, green: 0.3, blue: 0.9)),
        ]

        static func layer(at rate: Rate) -> Reel.Layer {
            Reel.Layer("bar", over: rate.start(of: 4)..<rate.start(of: 7)) { frame in
                [Tests.rectangle(Double(Int(bitPattern: frame.position)), 10, 3, 3, Picture.Color(red: 1, green: 1, blue: 0.2, alpha: 0.7))]
            }
        }

        static func reel(at rate: Rate = .ntsc, layered: Bool = false) -> Reel {
            Reel(
                Motion.Format(width: width, height: height, rate: rate),
                over: Picture.Color(gray: 0.5),
                parts: parts,
                layers: layered ? [layer(at: rate)] : []
            )
        }

        static func png(_ raster: Raster<Picture.Pixel>) throws -> [Byte] {
            W3C.PNG.serialize(try W3C.PNG.Image(raster), filter: .fixed(.up), level: .fast)
        }

        @Test func `a frame's PNG filtered by the row above holds the pixels the adaptive filter holds`() async throws {
            let frames = Self.reel().hosting()
            let raster = try await frames.drawn([2], as: { _, raster in raster })[0]
            let image = try W3C.PNG.Image(raster)
            let up = try W3C.PNG.parse(try Self.png(raster))
            let adaptive = try W3C.PNG.parse(W3C.PNG.serialize(image, level: .fast))
            #expect(up.rawPixels == adaptive.rawPixels)
            #expect(up.rawPixels == image.rawPixels)
        }

        @Test func `a window keeps only those frames of the chosen parts, in order, and leaves out a place past them`() {
            let reel = Self.reel()
            let held = reel.held(every: 1, of: ["b"], within: [2, 1, 9])
            #expect(held.positions == [4, 5] && held.places == [0, 1])
            #expect(reel.held(every: 1, of: ["b"], within: nil).positions == [3, 4, 5, 6, 7])
        }

        @Test func `a window of a draft still holds each frame from the last one drawn in its part`() {
            let held = Self.reel().held(every: 2, of: ["b"], within: [1, 2, 3])
            #expect(held.positions == [3, 5] && held.places == [0, 1, 1])
        }

        @Test func `a reel lasts the sum of its parts' frames`() throws {
            #expect(try Self.reel().frames == 10)
            #expect(try Reel(Motion.Format(width: 1, height: 1, rate: .thirty), parts: []).frames == 0)
        }

        @Test func `more frames than the largest count is an error`() {
            let parts = [Cardinal.max, .one].map { frames in Reel.Part("a", frames: frames) { _ in .empty } }
            let reel = Reel(Motion.Format(width: 1, height: 1, rate: .thirty), parts: parts)
            #expect(throws: Cardinal.Error.overflow) { try reel.frames }
        }

        @Test func `a frame past the largest signed number is found in its part, and a position no reel reaches in none`() {
            let long = Cardinal(UInt(Int.max))
            let reel = Reel(
                Motion.Format(width: 1, height: 1, rate: .thirty),
                parts: [Reel.Part("a", frames: long) { _ in .empty }, Reel.Part("b", frames: 2) { _ in .empty }, Reel.Part("a", frames: .max) { _ in .empty }]
            )
            let first = Ordinal(UInt(Int.max))
            let second = Ordinal(UInt(Int.max) + 1)
            #expect(reel.positions(of: ["b"]) == [first, second])
            #expect(reel.place(of: second) == Reel.Place(part: 1, key: "b", frame: 1))
            #expect(Self.reel().place(of: Ordinal(UInt.max)) == nil)
        }

        @Test func `a position no chosen part reaches draws the background, and a proof that asks for it fails`() async throws {
            let reel = Self.reel()
            let far = Ordinal(UInt.max)
            let background = try Raster(width: Self.width, height: Self.height, repeating: Pixel.BGRA(Picture.Color(gray: 0.5).pixel))
            #expect(try await reel.hosting(["b"], workers: 1).rasters([far]) == [background])
            #expect(reel.failure(.building(.size, at: far), of: ["b"]) == .frames(.building(.size, at: far)))
            await #expect(throws: Reel.Error.outside(far)) { try await reel.prints(Reel.Proof(stills: [far])) }
        }

        @Test func `a side larger than any raster has is the largest count`() {
            let large = Self.reel().scaled(by: 1e300)
            #expect(large.format.width == .max && large.format.height == .max)
            #expect(large.scaled(by: 1e300).format.width == .max)
        }

        @Test func `a reel without a side keeps it so at any scale`() {
            let flat = Reel(Motion.Format(width: 0, height: 5, rate: .thirty), parts: []).scaled(by: 3)
            #expect(flat.format.width == 0 && flat.format.height == 15)
        }

        @Test func `the rate of every step'th frame is the rate over the step, and no step is a step of one`() throws {
            let reel = Self.reel()
            #expect(try reel.rate(every: 2) == Rate(15_000, per: 1001))
            #expect(try reel.rate(every: 0) == .ntsc)
            #expect(try reel.rate(every: .max).period == Rate.ntsc.period * Rational(Integer(UInt.max)))
            #expect(reel.held(every: .max).positions == [0, 3, 8] && reel.held(every: 0).places == [0, 1, 2, 3, 4, 5, 6, 7, 8, 9])
        }

        @Test func `each frame falls in its part, at the part's own frame, across every cut and at any rate`() {
            for rate in [Rate.ntsc, .film, .thirty] {
                let reel = Self.reel(at: rate)
                let expected: [(part: Ordinal, key: String, frame: Ordinal)] = [
                    (0, "a", 0), (0, "a", 1), (0, "a", 2),
                    (2, "b", 0), (2, "b", 1), (2, "b", 2), (2, "b", 3), (2, "b", 4),
                    (3, "a", 0), (3, "a", 1),
                ]
                for (position, place) in expected.enumerated() {
                    #expect(reel.place(of: Ordinal(UInt(position))) == Reel.Place(part: place.part, key: place.key, frame: place.frame))
                }
                #expect(reel.place(of: 10) == nil)
                #expect(reel.place(of: 1000) == nil)
            }
        }

        @Test func `the positions of keys are every part with each key, the keys in the order given`() {
            let reel = Self.reel()
            #expect(reel.positions(of: ["b"]) == [3, 4, 5, 6, 7])
            #expect(reel.positions(of: ["a"]) == [0, 1, 2, 8, 9])
            #expect(reel.positions(of: ["b", "a"]) == [3, 4, 5, 6, 7, 0, 1, 2, 8, 9])
            #expect(reel.positions(of: ["empty", "none"]).isEmpty)
            #expect(reel.positions() == (0..<10).map { Ordinal(UInt($0)) })
        }

        @Test func `an instant of chosen parts is the reel's instant of its frame, at the same offset into it`() throws {
            let reel = Self.reel()
            let rate = reel.format.rate
            let quarter = rate.period * (try Rational(numerator: 1, denominator: 4))
            #expect(reel.instants([.zero, rate.start(of: 2) + quarter], of: ["b"]) == [rate.start(of: 3), rate.start(of: 5) + quarter])
            #expect(reel.instants([rate.start(of: 5), rate.start(of: 8)], of: ["b", "a"]) == [rate.start(of: 0), rate.start(of: 8)])
            #expect(reel.instants([rate.start(of: 5)], of: ["b"]) == [rate.start(of: 5)])
            #expect(reel.instants([quarter, rate.start(of: 7)], of: nil) == [quarter, rate.start(of: 7)])
        }

        @Test func `a layer is laid over the frames whose center falls in its lifetime, and over no other`() throws {
            let reel = Self.reel(layered: true)
            let counts = try reel.positions().map { try reel.picture(at: $0).elements.count }
            #expect(counts == [1, 1, 1, 1, 2, 2, 2, 1, 1, 1])
            let plain = Self.reel()
            #expect(try reel.picture(at: 3) == plain.picture(at: 3))
            #expect(try reel.picture(at: 7) == plain.picture(at: 7))
            var expected = try plain.picture(at: 5)
            expected.elements.append(contentsOf: try Self.layer(at: .ntsc).picture(Reel.Frame(position: 5, time: Rate.ntsc.centre(of: 5))).elements)
            #expect(try reel.picture(at: 5) == expected)
            #expect(try reel.picture(at: 10) == .empty)
        }

        @Test func `a reel's frames are its parts' own pictures drawn one by one, and a part chosen alone keeps its layers`() async throws {
            let reel = Self.reel()
            let expected = try Self.parts.flatMap { part in
                try (0..<Int(clamping: part.frames)).map { local in
                    let frame = Reel.Frame(position: Ordinal(UInt(local)), time: Rate.ntsc.centre(of: Integer(local)))
                    return try Motion.Hosting.Picture.raster(part.picture(frame), width: Self.width, height: Self.height, over: reel.background)
                }
            }
            #expect(try await reel.hosting(workers: 3).rasters(reel.positions()) == expected)
            let layered = Self.reel(layered: true)
            let chosen = try await layered.hosting(["b"], workers: 2).rasters([0, 1, 2, 3, 4])
            let whole = try await layered.hosting(workers: 2).rasters([3, 4, 5, 6, 7])
            #expect(chosen == whole)
            let background = try Raster(width: Self.width, height: Self.height, repeating: Pixel.BGRA(Picture.Color(gray: 0.5).pixel))
            #expect(try await layered.hosting(["b"], workers: 1).rasters([5]) == [background])
        }

        static func triangle(_ points: [(Double, Double)], _ color: Picture.Color) -> Picture.Element {
            let corners = points.map { Picture.Plane.Point<2>([$0.0, $0.1]) }
            let sides = zip(corners, corners.dropFirst() + corners.prefix(1)).map { start, end in
                Picture.Plane.Path.Segment.line(.init(start: start, end: end))
            }
            let path = Picture.Plane.Path(subpaths: [.init(start: corners[0], segments: sides, isClosed: true)])
            return .shape(Picture.Shape(path, fill: .init(.solid(color))))
        }

        @Test func `a reel at scale one is the reel, frame for frame`() async throws {
            let reel = Self.reel(layered: true)
            let same = reel.scaled(by: 1)
            #expect(same.format.width == reel.format.width && same.format.height == reel.format.height && same.scale == 1)
            #expect(try await same.hosting(workers: 2).rasters(reel.positions()) == reel.hosting(workers: 2).rasters(reel.positions()))
        }

        @Test func `a draft at half the scale is half as wide and high and close to the full frame made smaller`() async throws {
            let full = Reel(
                Motion.Format(width: 96, height: 64, rate: .thirty),
                over: Picture.Color(gray: 0.5),
                parts: [
                    Reel.Part("shapes", frames: 3) { frame in
                        let shift = Double(Int(bitPattern: frame.position)) * 3.3
                        return [
                            Tests.rectangle(7.3 + shift, 5.6, 41.7, 23.1, Picture.Color(red: 0.8, green: 0.2, blue: 0.1)),
                            Tests.rectangle(30.2, 20.9 + shift, 50.5, 31.4, Picture.Color(red: 0.1, green: 0.6, blue: 0.9, alpha: 0.6)),
                            Self.triangle([(4.4 + shift, 60.1), (52.7, 3.3 + shift), (90.9, 41.6)], .white),
                        ]
                    }
                ],
                layers: [Reel.Layer("bar", over: 0..<1) { _ in [Tests.rectangle(3.1, 48.2, 80.4, 9.7, .white)] }]
            )
            let draft = full.scaled(by: 0.5)
            #expect(draft.format.width == 48 && draft.format.height == 32 && draft.scale == 0.5)
            let large = try await full.hosting(workers: 1).drawn(full.positions()) { _, raster in
                (raster.resampled(width: 48, height: 32, .box) { (from: Picture.Pixel, to: Picture.Pixel, parameter: Float) in
                    from.interpolated(to: to, at: parameter)
                } ?? .empty).map { Pixel.BGRA($0) }
            }
            let small = try await draft.hosting(workers: 1).rasters(draft.positions())
            for (made, drawn) in zip(large, small) {
                let psnr = try #require(drawn.psnr(against: made))
                #expect(psnr > 40)
            }
            #expect(Reel(Motion.Format(width: 3, height: 1, rate: .thirty), parts: []).scaled(by: 0.5).format.width == 2)
            #expect(Reel(Motion.Format(width: 1, height: 1, rate: .thirty), parts: []).scaled(by: 0.1).format.width == 1)
        }

        @Test func `a draft draws its images at its own scale, as an image that coarse drawn smaller would`() async throws {
            let content: Picture = [
                Tests.rectangle(7.3, 5.6, 41.7, 23.1, Picture.Color(red: 0.8, green: 0.2, blue: 0.1)),
                Self.triangle([(4.4, 60.1), (52.7, 3.3), (90.9, 41.6)], .white),
            ]
            let area = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 96, ury: 64)
            @Sendable func shown(_ scale: Double) -> Picture {
                [.shape(Picture.Shape(Picture.Plane.Path(area), fill: .init(.image(Picture.Image(content, in: area, scale: scale)))))]
            }
            let fine = Reel(Motion.Format(width: 96, height: 64, rate: .thirty), parts: [Reel.Part("image", frames: 1) { _ in shown(4) }])
            let coarse = Reel(
                Motion.Format(width: 48, height: 32, rate: .thirty),
                parts: [
                    Reel.Part("image", frames: 1) { _ in [.group(Picture.Group(shown(2), transform: .scale(0.5, about: Picture.Plane.Point<2>([0.0, 0.0]))))] }
                ]
            )
            let draft = fine.scaled(by: 0.5)
            #expect(try await draft.hosting(workers: 1).rasters(draft.positions()) == coarse.hosting(workers: 1).rasters(coarse.positions()))
        }

        @Test func `a scene is a part drawn from its state at each frame's center`() throws {
            let scene = Motion.Scene(rate: .thirty, frames: 4) { time in time < Rate.thirty.start(of: 3) ? 0 : 1 }
            let part = Reel.Part("scene", scene: scene) { state in state == 0 ? .empty : [Tests.rectangle(0, 0, 1, 1, .white)] }
            #expect(part.frames == 4)
            let counts = try (0..<4).map { local in try part.picture(Reel.Frame(position: Ordinal(UInt(local)), time: .zero)).elements.count }
            #expect(counts == [0, 0, 0, 1])
        }

        @Test func `a printed sheet is the frames' sheet, and a still the frame at full size, each as a PNG, every frame drawn once`() async throws {
            let reel = Self.reel(layered: true)
            let sheet = Reel.Sheet("cut", frames: [2, 3, 4, 5, 9], columns: 2, gap: 1, fill: .white)
            let proof = Reel.Proof(sheets: [sheet, Reel.Sheet(frames: [0, 9], columns: 3)], stills: [5, 0])
            let prints = try await reel.prints(proof, workers: 3)
            let frames = reel.hosting(workers: 1)
            #expect(prints.sheets["cut"] == (try Self.png(try await frames.sheet([2, 3, 4, 5, 9], columns: 2, gap: 1, fill: .white))))
            #expect(prints.sheets[""] == (try Self.png(try await frames.sheet([0, 9], columns: 3, gap: 12, fill: Picture.Color(gray: 0.12)))))
            let full = try await frames.drawn([5, 0]) { _, raster in raster }
            #expect(prints.stills[5] == (try Self.png(full[0])))
            #expect(prints.stills[0] == (try Self.png(full[1])))
            #expect(prints.stills.count == 2)
            let part = try await reel.prints(Reel.Proof(stills: [1]), of: ["b"])
            let fourth = try await frames.drawn([4]) { _, raster in raster }
            #expect(part.stills[1] == (try Self.png(fourth[0])))
        }

        static func answering(_ raster: @escaping @Sendable (borrowing Picture) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel>) -> Picture.Drawing {
            Picture.Drawing(
                make: { input throws(Typesetting.Error) in try await Picture.Drawing.cpu.make(input.making) },
                draw: { input throws(Picture.Renderer.Error) in Picture.Drawing.Frame(pixels: .working(try raster(input.picture))) }
            )
        }

        @Test func `a proof's sheet no raster can hold, and a sheet, a still or a picture without pixels, are errors`() async throws {
            let store = try Self.store()
            let reel = Self.reel()
            let flat = Reel(Motion.Format(width: 0, height: 5, rate: .thirty), parts: Self.parts)
            await #expect(throws: Reel.Error.sheet(.count)) { try await reel.prints(Reel.Proof(sheets: [Reel.Sheet(frames: [0, 1], columns: 2, gap: .max)])) }
            await #expect(throws: Reel.Error.png(.dimensions)) { try await flat.prints(Reel.Proof(sheets: [Reel.Sheet(frames: [0], columns: 1)])) }
            await #expect(throws: Reel.Error.png(.dimensions)) { try await flat.prints(Reel.Proof(stills: [0]), store: store) }
            await #expect(throws: Reel.Error.png(.dimensions)) { try await flat.prints(Reel.Proof(pictures: ["plain": .empty])) }
            await #expect(throws: Reel.Error.frames(.renderer(.absent, at: 0))) { try await reel.prints(Reel.Proof(pictures: ["plain": .empty]), drawing: .absent) }
        }

        @Test func `a drawing that answers no pixels leaves its tile of the sheet empty`() async throws {
            let some = Self.answering { picture throws(Picture.Renderer.Error) in
                guard picture.elements.count == 1 else { return .empty }
                return try Raster(width: Self.width, height: Self.height, over: Picture.Color.white.pixel)
            }
            let prints = try await Self.reel(layered: true).prints(Reel.Proof(sheets: [Reel.Sheet(frames: [0, 4], columns: 2, gap: 3)]), drawing: some)
            let sheet = try W3C.PNG.parse(try #require(prints.sheets[""]))
            #expect(sheet.width == 15 && sheet.height == 8)
        }

        @Test func `a frame in sheets of several widths is read back from a store in each, and a damaged entry is drawn again`() async throws {
            let reel = Self.reel()
            let store = try Self.store()
            let proof = Reel.Proof(sheets: [Reel.Sheet("two", frames: [2], columns: 2), Reel.Sheet("three", frames: [2], columns: 3)], stills: [2])
            let first = try await reel.prints(proof, store: store)
            #expect(try await reel.prints(proof, store: store, drawing: .absent) == first)
            let key = try #require(
                store.key(try reel.picture(at: 2), width: Self.width, height: Self.height, over: reel.background.pixel, form: "proof tile 2,3 still PNG up")
            )
            let entry = try #require(store.cache.bytes(for: key))
            let marks = [UInt8](repeating: 0, count: 8)
            let damaged: [[Byte]] = [
                [], Array(entry.prefix(12)), Array(entry.prefix(40)), [Byte](bitPatterns: [255, 255, 255] + marks), [Byte](bitPatterns: marks),
                [Byte](bitPatterns: marks + [2]), [Byte](bitPatterns: marks + [0, 0]),
            ]
            for bytes in damaged {
                try store.cache.keep(bytes, for: key)
                #expect(try await reel.prints(proof, store: store) == first)
            }
        }

        @Test func `a part or layer drawn alone fails with its key where its building fails`() {
            let part = Reel.Part("part", frames: 1) { () throws(Typesetting.Error) in throw .size }
            let layer = Reel.Layer("layer", over: 0..<1) { () throws(Typesetting.Error) in throw .measure }
            let frame = Reel.Frame(position: 0, time: .zero)
            #expect(throws: Reel.Error.building("part", .size)) { try part.picture(frame) }
            #expect(throws: Reel.Error.building("layer", .measure)) { try layer.picture(frame) }
        }

        @Test func `a take or key of a part whose building fails names the part, and frames of two sizes are no take`() async throws {
            let failing = Reel.Part("broken", frames: 2) { () throws(Typesetting.Error) in throw .size }
            let reel = Reel(Motion.Format(width: Self.width, height: Self.height, rate: .ntsc), parts: [Self.part("a", frames: 2, .white), failing])
            await #expect(throws: Reel.Error.building("broken", .size)) { try await reel.take() }
            let store = try Self.store()
            await #expect(throws: Reel.Error.building("broken", .size)) { try await reel.key(store: store) }
            let wide = Self.answering { picture throws(Picture.Renderer.Error) in
                do throws(Raster<Picture.Pixel>.Error) {
                    return try Raster(width: Cardinal(UInt(picture.elements.count)), height: 1, repeating: Picture.Color.white.pixel)
                } catch {
                    throw .unsupported
                }
            }
            await #expect(throws: Reel.Error.take(.size(4))) { try await Self.reel(layered: true).take(drawing: wide) }
        }

        static func store() throws -> Picture.Store {
            Picture.Store.cpu(File.Cache(File.Directory(try File.Path(validating: Scratch.path()))))
        }

        @Test func `a proof printed again from a store is the proof printed first`() async throws {
            let reel = Self.reel(layered: true)
            let store = try Self.store()
            let proof = Reel.Proof(
                sheets: [Reel.Sheet("cut", frames: [2, 5], columns: 2)],
                stills: [5, 7],
                pictures: ["plain": .empty, "square": [Tests.rectangle(1, 1, 4, 4, .white)]]
            )
            let first = try await reel.prints(proof, store: store)
            let again = try await reel.prints(proof, store: store, drawing: .absent)
            #expect(again.sheets == first.sheets && again.stills == first.stills)
            #expect(first.stills.count == 2 && first.pictures.count == 2)
            #expect(first.pictures["plain"] != first.pictures["square"])
        }

        @Test func `the key of a reel is the same for the same frames and another for fewer`() async throws {
            let reel = Self.reel()
            let store = try Self.store()
            let key = try #require(try await reel.key(store: store))
            #expect(try await reel.key(store: store) == key)
            #expect(try await reel.key(every: 2, store: store) != key)
            #expect(try await reel.key(of: ["b"], store: store) != key)
        }

        @Test func `a draft draws every step'th frame and says which of them stands at each position`() async throws {
            let reel = Self.reel()
            let draft = reel.draft(["b"], every: 2)
            #expect(draft.places == [0, 0, 1, 1, 2])
            let drawn = try await reel.hosting().rasters([3, 5, 7])
            for (place, raster) in drawn.enumerated() {
                #expect(try await draft.feed.frame(at: Ordinal(UInt(place))) == raster)
            }
            #expect(try await draft.feed.frame(at: 3) == nil)
        }

        @Test func `an instant of chosen parts shows their frame, and none past their end`() async throws {
            let reel = Self.reel()
            let shown = try await reel.frames(at: [.zero, reel.format.rate.start(of: 5)], of: ["b"])
            #expect(shown[0] == (try await reel.hosting().rasters([3])[0]))
            #expect(shown[1] == nil)
        }

        @Test func `a layer of a timeline lives as long as the timeline's layer`() {
            let content: @Sendable (Reel.Frame) -> Picture = { _ in .empty }
            let layer = Reel.Layer("bar", Timeline.Layer(content, over: 0..<1))
            #expect(layer.alive(at: .zero) && !layer.alive(at: 1))
        }

        @Test func `a building failure with no layer at fault is named after the part shown`() {
            let failure = Motion.Hosting.Picture.Frames.Error.building(.measure, at: 3)
            #expect(Self.reel(layered: true).failure(failure) == .building("b", .measure))
        }

        @Test func `a proof that asks for a frame beyond the frames printed fails before drawing`() async {
            await #expect(throws: Reel.Error.outside(5)) {
                try await Self.reel().prints(Reel.Proof(stills: [5]), of: ["b"])
            }
            await #expect(throws: Reel.Error.outside(10)) {
                try await Self.reel().prints(Reel.Proof(sheets: [Reel.Sheet(frames: [10], columns: 1)]))
            }
        }

        @Test func `an overview is one sheet of at most sixty frames, ten to a row, and the first, middle and last frames`() {
            #expect(Reel.Proof.overview(of: 0) == Reel.Proof())
            #expect(Reel.Proof.overview(of: 1) == Reel.Proof(sheets: [Reel.Sheet(frames: [0], columns: 10)], stills: [0]))
            let ten = Reel.Proof.overview(of: 10)
            #expect(ten.sheets.map(\.frames) == [(0..<10).map { Ordinal(UInt($0)) }])
            #expect(ten.stills == [0, 5, 9])
            let long = Reel.Proof.overview(of: 130)
            #expect(long.sheets[0].frames.count == 44)
            #expect(long.sheets[0].frames.prefix(3) == [0, 3, 6])
            #expect(Reel.Proof.overview(of: 600).sheets[0].frames.count == 60)
        }

        @Test func `the numbered sequence and the movie's feed give every chosen frame in order, then nil`() async throws {
            let reel = Self.reel()
            let sequence = reel.sequence(["b"], workers: 2)
            let whole = try await reel.hosting(workers: 1).drawn([3, 4, 5, 6, 7]) { _, raster in raster }
            for (local, raster) in whole.enumerated() {
                #expect(try await sequence.frame(at: Ordinal(UInt(local)))?.get() == (try Self.png(raster)))
            }
            #expect(try await sequence.frame(at: 5) == nil)
            let movie = reel.movie(["a"], workers: 2)
            #expect(movie.frames == 5)
            #expect(try await movie.feed.frame(at: 3) == (try await reel.hosting(workers: 1).rasters([8]))[0])
            #expect(try await movie.feed.frame(at: 5) == nil)
        }

        @Test func `a feed asked at once for places far apart gives each caller its own frame`() async throws {
            let reel = Self.reel()
            let movie = reel.movie(ahead: 2, workers: 2)
            let expected = try await reel.hosting(workers: 1).rasters([1, 4, 8])
            async let early = movie.feed.frame(at: 1)
            async let late = movie.feed.frame(at: 8)
            async let middle = movie.feed.frame(at: 4)
            #expect(try await early == expected[0])
            #expect(try await late == expected[2])
            #expect(try await middle == expected[1])
        }

        @Test func `a layer's frames are those whose center falls in its lifetime, and a reel can drop its layers`() async throws {
            let reel = Self.reel(layered: true)
            #expect(reel.positions(ofLayer: "bar") == [4, 5, 6])
            #expect(reel.positions(ofLayer: "none") == [])
            let tick = try Rational(numerator: 1, denominator: 100_000)
            #expect(reel.positions(during: reel.format.rate.centre(of: 2)..<reel.format.rate.centre(of: 4)) == [2, 3])
            #expect(reel.positions(during: (reel.format.rate.centre(of: 2) + tick)..<(reel.format.rate.centre(of: 4) + tick)) == [3, 4])
            #expect(reel.positions(during: 0..<1000) == (0..<10).map { Ordinal(UInt($0)) })
            #expect(reel.positions(during: 1000..<2000) == [] && reel.positions(during: 0..<tick) == [] && reel.positions(during: (-2)..<(-1)) == [])
            let bare = reel.layered([])
            #expect(bare.layers.isEmpty)
            #expect(reel.layered(["bar"]).layers.count == 1)
            let plain = try await Self.reel().hosting(workers: 1).rasters([5])
            #expect(try await bare.hosting(workers: 1).rasters([5]) == plain)
            #expect(try await reel.hosting(workers: 1).rasters([5]) != plain)
        }

        @Test func `a proof prints pictures that are no frame alone at the reel's size, and overviews any frames`() async throws {
            let reel = Self.reel()
            let alone: Picture = [Tests.rectangle(2, 2, 4, 4, .white)]
            let proof = Reel.Proof(pictures: ["badge": alone])
            let prints = try await reel.prints(proof)
            let drawn = Motion.Hosting.Picture.Frames(width: Self.width, height: Self.height, over: Picture.Color(gray: 0.5), workers: 1) { _ in alone }
            let expected = try await drawn.drawn([0]) { _, raster in raster }
            #expect(prints.pictures["badge"] == (try Self.png(expected[0])))
            let some = Reel.Proof.overview(of: [4, 5, 6] as [Ordinal])
            #expect(some == Reel.Proof(sheets: [Reel.Sheet(frames: [4, 5, 6], columns: 10)], stills: [4, 5, 6]))
        }

        final class Built: Sendable {
            struct Counts {
                var count = 0
                var parts: [String: Int] = [:]
            }

            // SAFETY: a Mutex, not an actor: these fields change together in one step with no await inside; no atomic holds them.
            let counts = Mutex(Counts())
        }

        @Test func `asking for frames of one part builds that part's drawing once and no other part's`() async throws {
            let built = Built()
            func part(_ key: String, frames: Cardinal) -> Reel.Part {
                Reel.Part(key, frames: frames) {
                    built.counts.withLock { $0.parts[key, default: 0] += 1 }
                    return { frame in [Tests.rectangle(Double(Int(bitPattern: frame.position)), 2, 5, 6, .white)] }
                }
            }
            let reel = Reel(Motion.Format(width: Self.width, height: Self.height, rate: .ntsc), parts: [part("a", frames: 3), part("b", frames: 4), part("c", frames: 2)])
            #expect(try reel.frames == 9)
            #expect(reel.place(of: 5)?.key == "b")
            #expect(reel.positions(of: ["b"]) == [3, 4, 5, 6])
            #expect(built.counts.withLock { $0.parts.isEmpty })
            let frames = try await reel.hosting(["b"], workers: 3).rasters([0, 1, 2, 3])
            #expect(frames.count == 4)
            #expect(built.counts.withLock { $0.parts } == ["b": 1])
            let kept = Picture.Kept()
            _ = try reel.picture(at: 1, keeping: kept)
            _ = try reel.picture(at: 2, keeping: kept)
            #expect(built.counts.withLock { $0.parts } == ["a": 1, "b": 1])
        }

        @Test func `a scene's part built on demand draws as the scene's part drawn at once`() throws {
            let scene = Motion.Scene(rate: .thirty, frames: 4) { time in time < Rate.thirty.start(of: 3) ? 0 : 1 }
            let drawing: @Sendable (Int) -> Picture = { state in state == 0 ? .empty : [Tests.rectangle(0, 0, 1, 1, .white)] }
            let ready = Reel.Part("scene", scene: scene, picture: drawing)
            let later = Reel.Part("scene", scene: scene, building: { drawing })
            let frames = (0..<4).map { Reel.Frame(position: Ordinal(UInt($0)), time: .zero) }
            #expect(try frames.map { try ready.picture($0) } == frames.map { try later.picture($0) })
        }

        @Test func `a part whose building fails fails the reel's drawing with its key and that failure, built once`() async throws {
            let built = Built()
            let failing = Reel.Part("broken", frames: 2) { () throws(Typesetting.Error) in
                built.counts.withLock { $0.count += 1 }
                throw .size
            }
            let reel = Reel(Motion.Format(width: Self.width, height: Self.height, rate: .ntsc), parts: [Self.part("a", frames: 2, .white), failing])
            let kept = Picture.Kept()
            #expect(throws: Reel.Error.building("broken", .size)) { try reel.picture(at: 2, keeping: kept) }
            #expect(throws: Reel.Error.building("broken", .size)) { try reel.picture(at: 3, keeping: kept) }
            #expect(built.counts.withLock { $0.count } == 1)
            #expect(try reel.picture(at: 1) != .empty)
            await #expect(throws: Motion.Hosting.Picture.Frames.Error.building(.size, at: 1)) {
                try await reel.hosting(["broken"], workers: 1).rasters([1])
            }
            await #expect(throws: Reel.Error.building("broken", .size)) {
                try await reel.prints(Reel.Proof(stills: [3]))
            }
            #expect(reel.failure(.building(.size, at: 1), of: ["broken"]) == .building("broken", .size))
        }

        @Test func `a layer built on demand is built once, by the first frame it is laid over, and draws as one drawn at once`() async throws {
            let built = Built()
            let ready = Self.layer(at: .ntsc)
            let later = Reel.Layer("bar", over: ready.lifetime) {
                built.counts.withLock { $0.count += 1 }
                return { frame in
                    do throws(Reel.Error) {
                        return try ready.picture(frame)
                    } catch {
                        return .empty
                    }
                }
            }
            let reel = Reel(Motion.Format(width: Self.width, height: Self.height, rate: .ntsc), over: Picture.Color(gray: 0.5), parts: Self.parts, layers: [later])
            #expect(reel.positions(ofLayer: "bar") == [4, 5, 6])
            _ = try reel.picture(at: 2)
            #expect(built.counts.withLock { $0.count } == 0)
            let expected = try await Self.reel(layered: true).hosting(workers: 3).rasters(reel.positions())
            let frames = try await reel.hosting(workers: 3).rasters(reel.positions())
            #expect(frames == expected)
            #expect(built.counts.withLock { $0.count } == 1)
        }

        @Test func `a layer whose building fails fails the frames it is laid over with its key, and no other frame`() async throws {
            let built = Built()
            let failing = Reel.Layer("words", over: Rate.ntsc.start(of: 4)..<Rate.ntsc.start(of: 6)) { () throws(Typesetting.Error) in
                built.counts.withLock { $0.count += 1 }
                throw .size
            }
            let reel = Reel(Motion.Format(width: Self.width, height: Self.height, rate: .ntsc), parts: Self.parts, layers: [Self.layer(at: .ntsc), failing])
            #expect(try reel.picture(at: 3) != .empty)
            #expect(try reel.picture(at: 6) != .empty)
            #expect(built.counts.withLock { $0.count } == 0)
            let kept = Picture.Kept()
            #expect(throws: Reel.Error.building("words", .size)) { try reel.picture(at: 4, keeping: kept) }
            #expect(throws: Reel.Error.building("words", .size)) { try reel.picture(at: 5, keeping: kept) }
            #expect(built.counts.withLock { $0.count } == 1)
            await #expect(throws: Motion.Hosting.Picture.Frames.Error.building(.size, at: 1)) {
                try await reel.hosting(["b"], workers: 1).rasters([1])
            }
            #expect(reel.failure(.building(.size, at: 1), of: ["b"]) == .building("words", .size))
            #expect(reel.failure(.building(.size, at: 4)) == .building("words", .size))
        }
    }
#endif

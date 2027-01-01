#if Picture
    import Motion
    import Motion_Picture
    import Picture
    import Picture_CPU
    import Picture_Drawing
    import Picture_Store
    import File_Cache
    import File_System
    import IETF_RFC_1951
    import Picture_PNG
    import Test_Apple
    import Standard_Library_Extensions_Test_Support
    import Testing
    import Foundation
    import Synchronization

    @Suite(.hang, .deadline(.seconds(180)), .scratch) struct `Frames Tests` {
        typealias Tests = `Picture Tests`

        static let width: Cardinal = 48
        static let height: Cardinal = 30
        static let paper = Picture.Color(red: 0.96, green: 0.94, blue: 0.9)

        static let still: Picture.Image = Picture.Image(
            [
                Tests.rectangle(0, 0, 12, 12, Picture.Color(red: 0.1, green: 0.2, blue: 0.5)),
                Tests.rectangle(3, 2, 6.5, 4.25, Picture.Color(red: 0.9, green: 0.8, blue: 0.1, alpha: 0.6)),
            ],
            in: Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 12, ury: 12),
            scale: 2
        )

        static func square(_ x: Double, _ y: Double, _ side: Double, _ paint: Picture.Paint) -> Picture.Element {
            guard case .shape(var shape) = Tests.rectangle(x, y, side, side, .black) else { return Tests.rectangle(x, y, side, side, .black) }
            shape.fill = .init(paint)
            return .shape(shape)
        }

        @Test func `frames kept in a store are read back as drawing gives them, in the form asked for`() async throws {
            let path = Scratch.path()
            let store = Picture.Store.cpu(File.Cache(File.Directory(try File.Path(validating: path))))
            let plain = Motion.Hosting.Picture.Frames(width: Self.width, height: Self.height, over: Self.paper, workers: 2, picture: Self.picture)
            var kept = plain
            kept.store = store
            let positions: [Ordinal] = [0, 1, 2, 3]
            let movie = try await plain.rasters(positions)
            #expect(try await kept.rasters(positions) == movie)
            let never = Motion.Hosting.Picture.Frames(width: Self.width, height: Self.height, over: Self.paper, workers: 2, store: store, drawing: .absent, picture: Self.picture)
            #expect(try await never.rasters(positions) == movie)
            let sheet = try await plain.sheet(positions, columns: 2)
            #expect(try await kept.sheet(positions, columns: 2) == sheet)
            #expect(try await never.sheet(positions, columns: 2) == sheet)
            let key = try #require(store.key(Self.picture(0), width: Self.width, height: Self.height, over: Self.paper.pixel, form: "Picture::Picture.Encoded.Pixel deflate fast"))
            let entry = try #require(store.cache.bytes(for: key))
            #expect(try IETF.RFC.`1951`.decompress(entry).count == 16 + 4 * Int(clamping: Self.width) * Int(clamping: Self.height))
            await #expect(throws: Motion.Hosting.Picture.Frames.Error.self) { try await never.rasters([7]) }
        }

        @Test func `the deflated movie form reads back the frame the raw one does, value for value, and refuses what is not its own`() async throws {
            let raw = Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>.movie
            let deflated = Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>.deflated
            for raster in try await Self.frames(workers: 2).rasters([0, 1, 2, 3]) {
                let bytes = try #require(raw.bytes(raster))
                let kept = try #require(raw.frame(bytes))
                let packed = try #require(deflated.bytes(raster))
                let inflated = try #require(deflated.frame(packed))
                #expect(inflated == kept)
                #expect(kept == raster)
                #expect(packed.count < bytes.count)
                #expect(deflated.frame(bytes) == nil)
            }
            #expect(raw.name?(0) != deflated.name?(0))
        }

        static func expectSame<Frame: Sendable & Equatable>(_ form: Motion.Hosting.Picture.Frames.Form<Frame>) async throws {
            let frames = Self.frames(workers: 1)
            let working = try await frames.drawn([1]) { _, raster in raster }[0]
            let drawn = try await frames.drawn([1], as: form)[0]
            #expect(form.make(1, working) == drawn)
            let bytes = try #require(form.bytes(drawn))
            #expect(form.frame(bytes) == drawn)
        }

        @Test func `each form makes from working pixels the frame it makes from encoded ones, and reads it back`() async throws {
            try await Self.expectSame(.movie)
            try await Self.expectSame(.deflated)
            try await Self.expectSame(.buffer)
            try await Self.expectSame(.take)
            #expect(Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>.buffer.name?(0) != Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>.deflated.name?(0))
        }

        @Test func `a form made of a function alone keeps nothing to read back`() {
            let form = Motion.Hosting.Picture.Frames.Form { position, _ in position }
            #expect(form.name == nil && form.bytes(3) == nil && form.frame([]) == nil)
        }

        @Test func `PNG frames kept in a store are read back as they were made`() async throws {
            var frames = Self.frames(workers: 2)
            frames.store = Picture.Store.cpu(File.Cache(File.Directory(try File.Path(validating: Scratch.path()))))
            let made = try await frames.drawn([0, 1], as: .png).map { try $0.get() }
            frames.drawing = .absent
            #expect(try await frames.drawn([0, 1], as: .png).map { try $0.get() } == made)
        }

        @Test func `the key of frames tells their positions and form apart, and there is none without a store or a named form`() async throws {
            var frames = Self.frames(workers: 2)
            #expect(try await frames.key(of: [0, 1], as: .take) == nil)
            frames.store = Picture.Store.cpu(File.Cache(File.Directory(try File.Path(validating: Scratch.path()))))
            let key = try #require(try await frames.key(of: [0, 1], as: .take))
            #expect(try await frames.key(of: [0, 1], as: .take) == key)
            #expect(try await frames.key(of: [1, 0], as: .take) != key)
            #expect(try await frames.key(of: [0, 1], as: Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>.movie) != key)
            #expect(try await frames.key(of: [0, 1], as: Motion.Hosting.Picture.Frames.Form { position, _ in position }) == nil)
        }

        @Sendable static func picture(_ position: Ordinal) -> Picture {
            let step = Double(Int(bitPattern: position))
            var moved = still
            moved.placement = Matrix<3, 3, Double>(Picture.Transform(rows: [[1, 0, 30], [0, 1, 14]])).multiplied(by: moved.placement)
            return [
                square(2, 2, 12, .image(still)),
                square(30, 14, 12, .image(moved)),
                Tests.rectangle(4 + step * 2.5, 6 + step * 0.75, 9, 7, Picture.Color(red: 0.85, green: 0.35, blue: 0.2, alpha: 0.8)),
                .layer(.init([Tests.rectangle(40 - step * 3, 3, 6, 20, Picture.Color(red: 0.2, green: 0.7, blue: 0.4))], effects: [.blur(.init(deviation: 1.5))])),
            ]
        }

        static func plain(_ position: Ordinal) throws -> Raster<Pixel.BGRA> {
            try Motion.Hosting.Picture.raster(picture(position), width: width, height: height, over: paper)
        }

        static func frames(workers: Cardinal?) -> Motion.Hosting.Picture.Frames {
            Motion.Hosting.Picture.Frames(width: width, height: height, over: paper, workers: workers, picture: picture)
        }

        @Test func `frames drawn side by side are the frames drawn one by one, pixel for pixel, in the order asked, on any number of workers`() async throws {
            let positions: [Ordinal] = [7, 0, 3, 3, 11, 1, 2, 9, 4, 5, 6, 8, 10, 0]
            let expected = try positions.map(Self.plain)
            #expect(expected[0] != expected[1])
            for workers: Cardinal? in [1, 2, 5, 32, nil] {
                let frames = Self.frames(workers: workers)
                #expect(try await frames.rasters(positions) == expected)
                #expect(try await frames.rasters(positions) == expected)
                let places = try await frames.drawn(positions) { position, raster in
                    raster.width == Self.width && raster.height == Self.height ? position : .zero
                }
                #expect(places == positions)
            }
            #expect(try await Self.frames(workers: 3).rasters([]).isEmpty)
            #expect(Self.frames(workers: 0).workers == 1)
        }

        @Test func `a sheet is the frames made smaller by the box filter and tiled, a row of columns at a time`() async throws {
            let positions: [Ordinal] = [0, 2, 4, 6, 8]
            let sheet = try await Self.frames(workers: 3).sheet(positions, columns: 3, gap: 2, fill: .white)
            let tiles = try positions.map { position in
                var raster = try Raster<Picture.Pixel>(width: Self.width, height: Self.height, repeating: Self.paper.pixel)
                try Picture.Renderer.cpu.render(Self.picture(position), into: &raster)
                return raster.resampled(width: 16, height: 10, .box) { (from: Picture.Pixel, to: Picture.Pixel, parameter: Float) in
                    from.interpolated(to: to, at: parameter)
                } ?? .empty
            }
            #expect(try sheet == Raster(tiling: tiles, columns: 3, gap: 2, fill: Picture.Color.white.pixel))
            #expect(sheet.width == Cardinal(52))
        }

        @Test func `a feed hands over every frame once asked in order, the same frame when asked again or out of order, and nothing past the end`() async throws {
            let feed = Self.frames(workers: 3).feed(first: 10, ahead: 4)
            for position: Ordinal in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 9, 2, 7] {
                #expect(try await feed.frame(at: position) == Self.plain(position))
            }
            #expect(try await feed.frame(at: 10) == nil)
            #expect(try await feed.frame(at: 400) == nil)
            let places = Self.frames(workers: 2).feed(first: 3) { position, _ in position }
            #expect(try await places.frame(at: 2) == 2)
            #expect(try await places.frame(at: 3) == nil)
        }

        @Test func `the largest counts of workers and of frames ahead, and the largest position, are taken as any other`() async throws {
            let frames = Self.frames(workers: .max)
            #expect(try await frames.rasters([0, 1]) == [Self.plain(0), Self.plain(1)])
            #expect(try await frames.feed(first: 2).frame(at: 1) == Self.plain(1))
            let feed = Self.frames(workers: 2).feed(first: 3, ahead: .max)
            #expect(try await feed.frame(at: 1) == Self.plain(1))
            #expect(try await feed.frame(at: Ordinal(UInt.max)) == nil)
        }

        @Test func `written pixels are read from any place, and a place past the end or a size past the bytes gives nothing`() throws {
            let raster = try Raster(width: 3, height: 2, repeating: Self.paper.pixel)
            let bytes = Motion.Hosting.Picture.Frames.working(raster)
            #expect(bytes.prefix(16) == [Byte](bitPatterns: [3, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] as [UInt8])[...])
            let shifted = [Byte](bitPatterns: [7, 7, 7] as [UInt8]) + bytes + [Byte](bitPatterns: [9] as [UInt8])
            let read = try #require(Motion.Hosting.Picture.Frames.working(shifted, from: 3))
            #expect(read.raster == raster && read.end == bytes.count + 3)
            #expect(Motion.Hosting.Picture.Frames.working(bytes.dropLast(), from: 0) == nil)
            for place in [UInt(bytes.count), UInt(Int.max), UInt(Int.max) + 1, .max] {
                #expect(Motion.Hosting.Picture.Frames.working(bytes, from: Ordinal(place)) == nil)
                #expect(Motion.Hosting.Picture.Frames.number(bytes, at: Ordinal(place)) == .max)
            }
            let wide = [Byte](bitPatterns: [UInt8](repeating: 255, count: 16)) + bytes
            #expect(Motion.Hosting.Picture.Frames.working(wide, from: 0) == nil)
            #expect(Motion.Hosting.Picture.Frames.working(Self.flat, from: 0) == nil)
        }

        static let flat = [Byte](bitPatterns: [UInt8](repeating: 0, count: 8) + [UInt8](repeating: 255, count: 8))

        @Test func `a kept frame cut short, of another size or of a size no raster has is not read back`() throws {
            let movie = Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>.movie
            let take = Motion.Hosting.Picture.Frames.Form<Motion.Take.Frame>.take
            let raster = try Raster(width: 3, height: 2, repeating: Pixel.BGRA(Self.paper.pixel))
            let whole = try #require(movie.bytes(raster))
            let taken = try #require(take.bytes(Motion.Take.Frame(compressing: raster)))
            #expect(movie.frame(whole) == raster && take.frame(taken) != nil)
            #expect(movie.frame(try #require(movie.bytes(.empty))) == .empty)
            #expect(movie.frame([]) == nil && take.frame([]) == nil)
            #expect(movie.frame(whole.dropLast()) == nil && take.frame(taken.dropLast(4)) == nil)
            #expect(movie.frame(Self.flat) == nil && take.frame(Self.flat) == nil)
        }

        @Test func `a frame of no pixels is no PNG, and its failure is not kept`() {
            let png = Motion.Hosting.Picture.Frames.Form<Result<[Byte], W3C.PNG.Image.Error>>.png
            let made = png.make(0, .empty)
            #expect(throws: W3C.PNG.Image.Error.dimensions) { try made.get() }
            #expect(png.bytes(made) == nil)
        }

        @Test func `a store that can keep nothing leaves the frames as they are drawn`() async throws {
            var frames = Self.frames(workers: 1)
            frames.store = Picture.Store.cpu(File.Cache(File.Directory(try File.Path(validating: "/dev/null/store"))))
            #expect(try await frames.rasters([1]) == [Self.plain(1)])
        }

        @Test func `frames have no key where a picture cannot be written, and the failure where one cannot be built`() async throws {
            var bytes = try Motion.Take([Self.plain(0)], rate: .thirty).written()
            bytes[60] = Byte(bitPattern: ~bytes[60].bitPattern)
            let take = try Motion.Take(written: bytes)
            let store = Picture.Store.cpu(File.Cache(File.Directory(try File.Path(validating: Scratch.path()))))
            let frames = Motion.Hosting.Picture.Frames(width: Self.width, height: Self.height, workers: 1, store: store) { position throws(Typesetting.Error) in
                guard position == 0 else { throw .size }
                return Picture(take, at: .zero)
            }
            #expect(try await frames.key(of: [0], as: .take) == nil)
            await #expect(throws: Motion.Hosting.Picture.Frames.Error.building(.size, at: 1)) { try await frames.key(of: [1], as: .take) }
        }

        @Test func `a sheet no raster can hold is an error, and a drawing that answers no pixels leaves its tile empty`() async throws {
            var frames = Self.frames(workers: 1)
            await #expect(throws: Motion.Hosting.Picture.Frames.Error.sheet(.count)) { try await frames.sheet([0, 1], columns: 2, gap: .max) }
            frames.drawing = Picture.Drawing(
                make: { input throws(Typesetting.Error) in try await Picture.Drawing.cpu.make(input.making) },
                draw: { _ throws(Picture.Renderer.Error) in Picture.Drawing.Frame(pixels: .working(.empty)) }
            )
            let sheet = try await frames.sheet([0, 1], columns: 2, gap: 3)
            #expect(sheet.width == 3 && sheet.height == 0)
        }

        final class Draws: Sendable {
            let count = Atomic<Int>(0)
        }

        static func shown(_ position: Ordinal) -> Ordinal { Int(bitPattern: position) < 6 ? 2 : 9 }

        @Test func `a picture held over frames is drawn once, and each of its frames is made at its own position`() async throws {
            let draws = Draws()
            let counting = Picture.Renderer(render: { (picture: borrowing Picture, raster: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error) in
                draws.count.add(1, ordering: .sequentiallyConsistent)
                try Picture.Renderer.cpu.render(picture, into: &raster)
            })
            let held = Motion.Hosting.Picture.Frames(width: Self.width, height: Self.height, over: Self.paper, workers: 4, drawing: Picture.Drawing(counting)) { position in
                Self.picture(Self.shown(position))
            }
            let positions: [Ordinal] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
            let made = try await held.drawn(positions) { position, raster in (position, raster.map { Pixel.BGRA($0) }) }
            #expect(made.map(\.0) == positions)
            #expect(made.map(\.1) == (try positions.map { try Self.plain(Self.shown($0)) }))
            #expect(draws.count.load(ordering: .sequentiallyConsistent) == 2)
            let feed = held.feed(first: 10, ahead: 3)
            draws.count.store(0, ordering: .sequentiallyConsistent)
            for position in positions { #expect(try await feed.frame(at: position) == Self.plain(Self.shown(position))) }
            #expect(draws.count.load(ordering: .sequentiallyConsistent) == 2)
        }

        static func drawing(_ draw: @escaping @Sendable (Picture) async throws(Picture.Renderer.Error) -> Void) -> Picture.Drawing {
            Picture.Drawing(
                make: { input throws(Typesetting.Error) in try await Picture.Drawing.cpu.make(input.making) },
                draw: { input throws(Picture.Renderer.Error) in
                    try await draw(input.picture)
                    return try await Picture.Drawing.cpu.draw(input.picture, width: input.width, height: input.height, over: input.background, as: input.form)
                }
            )
        }

        static func held(until cancelled: AsyncStream<Void>.Continuation) async throws(Picture.Renderer.Error) {
            let (never, open) = AsyncStream<Void>.makeStream()
            for await _ in never {}
            open.finish()
            cancelled.finish()
            throw .absent
        }

        @Test func `the frames ahead of a place are no longer drawn once another place is asked`() async throws {
            let (cancelled, cancel) = AsyncStream<Void>.makeStream()
            var frames = Self.frames(workers: 1)
            frames.drawing = Self.drawing { picture throws(Picture.Renderer.Error) in
                if picture == Self.picture(1) { try await Self.held(until: cancel) }
            }
            let feed = frames.feed(first: 9, ahead: 1)
            #expect(try await feed.frame(at: 0) == Self.plain(0))
            #expect(try await feed.frame(at: 8) == Self.plain(8))
            for await _ in cancelled {}
        }

        @Test func `the frames ahead of one caller's place are no longer drawn once another caller's place is kept`() async throws {
            let (cancelled, cancel) = AsyncStream<Void>.makeStream()
            let (started, start) = AsyncStream<Void>.makeStream()
            let (gate, open) = AsyncStream<Void>.makeStream()
            var frames = Self.frames(workers: 1)
            frames.drawing = Self.drawing { picture throws(Picture.Renderer.Error) in
                if picture == Self.picture(1) { try await Self.held(until: cancel) }
                if picture == Self.picture(6) {
                    start.finish()
                    for await _ in gate {}
                }
            }
            let feed = frames.feed(first: 9, ahead: 1)
            async let late = feed.frame(at: 6)
            for await _ in started {}
            #expect(try await feed.frame(at: 0) == Self.plain(0))
            open.finish()
            #expect(try await late == Self.plain(6))
            for await _ in cancelled {}
        }

        @Test func `a frame that fails ends the drawing of the others`() async throws {
            let (cancelled, cancel) = AsyncStream<Void>.makeStream()
            var frames = Self.frames(workers: 2)
            frames.drawing = Self.drawing { picture throws(Picture.Renderer.Error) in
                if picture == Self.picture(1) { try await Self.held(until: cancel) }
                throw .unsupported
            }
            await #expect(throws: Motion.Hosting.Picture.Frames.Error.renderer(.unsupported, at: 0)) { try await frames.rasters([0, 1]) }
            for await _ in cancelled {}
        }

        @Test func `a feed asked past its end still holds the stretch it made`() async throws {
            let made = Draws()
            let feed = Self.frames(workers: 1).feed(first: 3) { position, _ in
                made.count.add(1, ordering: .sequentiallyConsistent)
                return position
            }
            #expect(try await feed.frame(at: 0) == 0)
            #expect(try await feed.frame(at: 3) == nil)
            #expect(try await feed.frame(at: 2) == 2)
            #expect(made.count.load(ordering: .sequentiallyConsistent) == 3)
        }

        @Test func `a feed keeps the last four pictures it drew, and draws an older one again`() async throws {
            let draws = Draws()
            let counted = Self.drawing { _ throws(Picture.Renderer.Error) in draws.count.add(1, ordering: .sequentiallyConsistent) }
            let shown: [Ordinal] = [0, 1, 2, 3, 0, 4, 0]
            let frames = Motion.Hosting.Picture.Frames(width: Self.width, height: Self.height, over: Self.paper, workers: 1, drawing: counted) { position in
                Self.picture(shown[Int(bitPattern: position)])
            }
            let feed = frames.feed(first: 7, ahead: 1)
            for (place, position) in shown.enumerated() { #expect(try await feed.frame(at: Ordinal(UInt(place))) == Self.plain(position)) }
            #expect(draws.count.load(ordering: .sequentiallyConsistent) == 6)
        }

        @Test func `a picture that failed once is drawn again, and then kept as any other`() async throws {
            let draws = Draws()
            let failing = Self.drawing { _ throws(Picture.Renderer.Error) in
                guard draws.count.add(1, ordering: .sequentiallyConsistent).newValue > 1 else { throw .unsupported }
            }
            let frames = Motion.Hosting.Picture.Frames(width: Self.width, height: Self.height, over: Self.paper, workers: 1, drawing: failing) { _ in Self.picture(0) }
            let feed = frames.feed(first: 3, ahead: 1)
            await #expect(throws: Motion.Hosting.Picture.Frames.Error.renderer(.unsupported, at: 0)) { try await feed.frame(at: 0) }
            for position: Ordinal in [0, 1, 2] { #expect(try await feed.frame(at: position) == Self.plain(0)) }
            #expect(draws.count.load(ordering: .sequentiallyConsistent) == 2)
        }

        @Test func `a stretch asked while a stretch let go still draws its picture has every frame made`() async throws {
            let started = DispatchSemaphore(value: 0)
            let open = DispatchSemaphore(value: 0)
            let draws = Draws()
            let held = Self.picture(9)
            let gated = Picture.Renderer(render: { (picture: borrowing Picture, raster: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error) in
                if picture == held,
                    draws.count.add(1, ordering: .sequentiallyConsistent).newValue == 1
                {
                    started.signal()
                    open.wait()
                }
                try Picture.Renderer.cpu.render(picture, into: &raster)
            })
            let frames = Motion.Hosting.Picture.Frames(width: Self.width, height: Self.height, over: Self.paper, workers: 2, drawing: Picture.Drawing(gated)) { position in
                Self.picture(Int(bitPattern: position) < 3 ? 0 : 9)
            }
            let feed = frames.feed(first: 6, ahead: 3)
            #expect(try await feed.frame(at: 0) == Self.plain(0))
            await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                DispatchQueue.global().async {
                    started.wait()
                    done.resume()
                }
            }
            #expect(try await feed.frame(at: 4) == Self.plain(9))
            #expect(try await feed.frame(at: 5) == Self.plain(9))
            open.signal()
        }

        @Test func `a movie's frames are asked of the renderer as encoded pixels, and equal those it would encode on the CPU`() async throws {
            let encoding = Picture.Renderer(
                render: { (_: borrowing Picture, _: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error) in throw .absent },
                encode: { (picture: borrowing Picture, raster: Raster<Picture.Pixel>) throws(Picture.Renderer.Error) -> Raster<Pixel.BGRA> in
                    try Picture.Renderer.cpu.encoded(picture, over: raster)
                }
            )
            let frames = Motion.Hosting.Picture.Frames(width: Self.width, height: Self.height, over: Self.paper, workers: 3, drawing: Picture.Drawing(encoding), picture: Self.picture)
            let positions: [Ordinal] = [0, 4, 4, 9]
            #expect(try await frames.rasters(positions) == (try positions.map(Self.plain)))
            let feed = frames.feed(first: 6, ahead: 2)
            for position: Ordinal in [0, 1, 2, 3, 4, 5] { #expect(try await feed.frame(at: position) == Self.plain(position)) }
        }

        @Test func `a drawing that answers encoded pixels where working ones were asked still gives each frame`() async throws {
            let cpu = Picture.Drawing.cpu
            let encoding = Picture.Drawing(
                make: { input throws(Typesetting.Error) in try await cpu.make(input.making) },
                draw: { input throws(Picture.Renderer.Error) in
                    let ground = try Raster(width: input.width, height: input.height, over: input.background)
                    return Picture.Drawing.Frame(pixels: .encoded(try Picture.Renderer.cpu.encoded(input.picture, over: ground)))
                }
            )
            var frames = Self.frames(workers: 2)
            frames.drawing = encoding
            let made = try await frames.drawn([0, 4]) { _, raster in raster.map { Pixel.BGRA($0) } }
            #expect(made == (try [0, 4].map(Self.plain)))
        }

        @Test func `a frame the renderer refuses fails the run with its position`() async throws {
            let frames = Motion.Hosting.Picture.Frames(width: Self.width, height: Self.height, workers: 4) { position in
                guard position == 5 else { return Self.picture(position) }
                let empty = Picture.Image(.empty, in: Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 0, ury: 4), scale: 1)
                return [Self.square(0, 0, 4, .image(empty))]
            }
            await #expect(throws: Motion.Hosting.Picture.Frames.Error.renderer(.unsupported, at: 5)) {
                _ = try await frames.rasters([0, 1, 2, 3, 4, 5, 6, 7])
            }
            await #expect(throws: Motion.Hosting.Picture.Frames.Error.renderer(.unsupported, at: 5)) {
                _ = try await frames.feed(first: 8).frame(at: 1)
            }
            #expect(try await frames.rasters([0, 1, 2, 3, 4]).count == 5)
        }
    }
#endif

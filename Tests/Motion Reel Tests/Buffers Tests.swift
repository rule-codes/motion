#if Timeline
    #if Metal && canImport(Metal) && canImport(AVFoundation)
        import Motion
        import Motion_AVFoundation
        import Motion_Picture
        @testable import Motion_Reel_Metal
        import Motion_Reel
        import Picture
        import Picture_Metal
        import Picture_Store
        import File_Cache
        import File_System
        import Test_Apple
        import Standard_Library_Extensions_Test_Support
        import Testing
        import Synchronization
        import Thread

        @Suite(.hang, .deadline(.seconds(180)), .scratch) struct `Buffers Tests` {
            static func raster(_ frame: Motion.Encoding.Frame?, width: Int, height: Int) throws -> Raster<Pixel.BGRA> {
                let frame = try #require(frame)
                return try #require(frame.raster(width: Cardinal(UInt(width)), height: Cardinal(UInt(height))))
            }

            @Test func `a frame the GPU drew is kept in the store and read back from it as it was drawn`() async throws {
                guard let context = Picture.Renderer.Metal.Owner() else { return }
                let store = Picture.Store(File.Cache(File.Directory(try File.Path(validating: Scratch.path()))), edition: Picture.Renderer.Metal.edition)
                let paper = Picture.Color(red: 0.96, green: 0.94, blue: 0.9)
                var frames = Motion.Hosting.Picture.Frames(width: 48, height: 30, over: paper, workers: 2, picture: Drawn.picture)
                frames.store = store
                let (width, height) = (Int(clamping: frames.width), Int(clamping: frames.height))
                let positions: [Ordinal] = [0, 1, 2, 3]
                let drawing = try #require(frames.buffers(through: [context], first: Cardinal(UInt(positions.count))))
                var drawn: [Raster<Pixel.BGRA>] = []
                for position in positions {
                    let frame = try await drawing.frame(at: position)
                    guard case .buffer = try #require(frame) else {
                        Issue.record("frame \(position) was not drawn into a pixel buffer")
                        continue
                    }
                    let read = try Self.raster(frame, width: width, height: height)
                    let blank = try Raster<Picture.Pixel>(width: frames.width, height: frames.height, repeating: frames.background.pixel)
                    let encoded = try await context.encoded(try frames.picture(position, Picture.Kept()), over: blank)
                    let differences = zip(read.pixels, encoded.pixels).map { a, b in
                        [Int(a.red) - Int(b.red), Int(a.green) - Int(b.green), Int(a.blue) - Int(b.blue), Int(a.alpha) - Int(b.alpha)].map(abs).max() ?? 0
                    }
                    #expect(differences.max() ?? 0 <= 2, "the buffer read back is the frame the renderer encodes, within two levels")
                    drawn.append(read)
                }
                let form = Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>.buffer
                let name = try #require(form.name)
                var keys: [File.Cache.Key] = []
                for position in positions {
                    let picture = try frames.picture(position, Picture.Kept())
                    let key = store.key(picture, width: frames.width, height: frames.height, over: frames.background.pixel, form: name(position))
                    keys.append(try #require(key))
                }
                await drawing.kept()
                for key in keys { #expect(store.cache.bytes(for: key) != nil) }
                let reading = try #require(frames.buffers(through: [context], first: Cardinal(UInt(positions.count))))
                for (index, position) in positions.enumerated() {
                    let frame = try await reading.frame(at: position)
                    guard case .raster(let read) = try #require(frame) else {
                        Issue.record("frame \(index) was drawn again, not read from the store")
                        continue
                    }
                    #expect(read == drawn[index])
                }
            }

            @Test func `several contexts draw the frames one context draws`() async throws {
                guard let alone = Picture.Renderer.Metal.Owner() else { return }
                let several = (0..<3).compactMap { _ in Picture.Renderer.Metal.Owner(among: 3) }
                try #require(several.count == 3)
                let paper = Picture.Color(red: 0.96, green: 0.94, blue: 0.9)
                let frames = Motion.Hosting.Picture.Frames(width: 48, height: 30, over: paper, workers: 2, picture: Drawn.picture)
                let (width, height) = (Int(clamping: frames.width), Int(clamping: frames.height))
                let count = 8
                let one = try #require(frames.buffers(through: [alone], first: Cardinal(UInt(count))))
                let many = try #require(frames.buffers(through: several, first: Cardinal(UInt(count))))
                for position in 0..<count {
                    let expected = try Self.raster(try await one.frame(at: Ordinal(UInt(position))), width: width, height: height)
                    let drawn = try Self.raster(try await many.frame(at: Ordinal(UInt(position))), width: width, height: height)
                    #expect(drawn == expected, "frame \(position) is the same from either")
                }
                #expect(frames.buffers(through: [], first: 1) == nil, "no context draws no frames")
            }

            @Test func `the frames still being kept stay bounded as the film grows`() async throws {
                guard let context = Picture.Renderer.Metal.Owner() else { return }
                let store = Picture.Store(File.Cache(File.Directory(try File.Path(validating: Scratch.path()))), edition: Picture.Renderer.Metal.edition)
                let paper = Picture.Color(red: 0.96, green: 0.94, blue: 0.9)
                var frames = Motion.Hosting.Picture.Frames(width: 48, height: 30, over: paper, workers: 1, picture: Drawn.picture)
                frames.store = store
                let count = 16
                let drawing = try #require(frames.buffers(through: [context], first: Cardinal(UInt(count))))
                let ahead = await drawing.ahead
                for position in 0..<count {
                    _ = try await drawing.frame(at: Ordinal(UInt(position)))
                    #expect(await drawing.keeping.count <= 2 * ahead, "frame \(position): no more than the frames drawn ahead are still being kept")
                }
                await drawing.kept()
            }

            @Test func `a frame is kept on a keeper's thread, never on the cooperative pool, so a long keeping leaves the pool free`() async {
                let keepers = Motion.Hosting.Picture.Frames.Buffers.keepers
                // SAFETY: a Mutex, not an actor: one value written from synchronous code and read after it; no atomic holds this type.
                let on = Mutex<Bool?>(nil)
                await Motion.Hosting.Picture.Frames.Buffers.keeping { on.withLock { $0 = keepers.isIsolatingCurrentContext() } }.value
                #expect(on.withLock { $0 } == true)
            }

            @Test func `a frame drawn for a call that a later call has passed is not kept as the last`() async throws {
                guard let context = Picture.Renderer.Metal.Owner() else { return }
                let paper = Picture.Color(red: 0.96, green: 0.94, blue: 0.9)
                let frames = Motion.Hosting.Picture.Frames(width: 48, height: 30, over: paper, workers: 2, picture: Drawn.picture)
                let drawing = try #require(frames.buffers(through: [context], first: 4))
                let passed = try #require(try await drawing.frame(at: 1))
                _ = try await drawing.frame(at: 2)
                await drawing.hold(.success(passed), at: 1, turn: 1)
                #expect(await drawing.last?.place == 2)
            }
        }
    #endif
#endif

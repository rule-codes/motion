#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Motion_Picture
    import Picture_Drawing
    import Testing

    extension Allocations {
        static let framesPicture = Motion.Hosting.Picture.Frames(width: 8, height: 6, workers: 1) { _ in Self.pictureDrawn }
        static let framesKeeping = Motion.Hosting.Picture.Frames(width: 8, height: 6, workers: 1, keeping: { _, _ in Self.pictureDrawn })
        static let framesWorking = Raster<Picture.Pixel>(width: 8, height: 6) { _, _ in Picture.Color.white.pixel } ?? .empty
        static let framesWorkingBytes = Motion.Hosting.Picture.Frames.working(framesWorking)
        static let framesPositions: [Ordinal] = [0, 1]

        @Test
        func `Motion.Hosting.Picture.Frames.init(width:height:over:workers:store:drawing:keeping:) makes the answer`() {
            // CEILING: the closure's context and the CPU drawing.
            Self.record("Motion.Hosting.Picture.Frames.init(width:height:over:workers:store:drawing:keeping:)", expected: 3) {
                Benchmark.consume(Motion.Hosting.Picture.Frames(width: 8, height: 6, workers: 1, keeping: { _, _ in Self.pictureDrawn }))
            }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.init(width:height:over:workers:store:drawing:picture:) makes the answer`() {
            // CEILING: the closures' contexts and the CPU drawing.
            Self.record("Motion.Hosting.Picture.Frames.init(width:height:over:workers:store:drawing:picture:)", expected: 4) {
                Benchmark.consume(Motion.Hosting.Picture.Frames(width: 8, height: 6, workers: 1) { _ in Self.pictureDrawn })
            }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.tile(columns:) allocates nothing`() {
            Self.record("Motion.Hosting.Picture.Frames.tile(columns:)", expected: 0) { Benchmark.consume(Self.framesPicture.tile(columns: 2)) }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.feed(first:ahead:) makes the feed`() {
            // CEILING: the feed actor and its recent pictures.
            Self.record("Motion.Hosting.Picture.Frames.feed(first:ahead:)", expected: 3) { Benchmark.consume(Self.framesPicture.feed(first: 2, ahead: 1)) }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.feed(first:ahead:as:) of a function makes the feed`() {
            // CEILING: the feed actor, its recent pictures and the form.
            Self.record("Motion.Hosting.Picture.Frames.feed(first: Cardinal, ahead: Cardinal?, as: (_ position: Ordinal, _ raster: Raster<Picture::Picture.Pixel>) -> Frame)", expected: 5) {
                Benchmark.consume(Self.framesPicture.feed(first: 2, ahead: 1, as: { position, _ in position }))
            }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.feed(first:ahead:as:) of a form makes the feed`() {
            // CEILING: the feed actor and its recent pictures.
            Self.record("Motion.Hosting.Picture.Frames.feed(first: Cardinal, ahead: Cardinal?, as: Form<Frame>)", expected: 5) {
                Benchmark.consume(Self.framesPicture.feed(first: 2, ahead: 1, as: .take))
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Motion.Hosting.Picture.Frames.Feed.frame(at:) draws a stretch`() async {
            // CEILING: a fresh feed draws its first stretch on tasks of their own.
            Self.record("Motion.Hosting.Picture.Frames.Feed.frame(at:)", expected: 80) {
                let feed = Self.framesPicture.feed(first: 2, ahead: 1)
                do throws(Motion.Hosting.Picture.Frames.Error) { Benchmark.consume(try await feed.frame(at: 0)) } catch { Issue.record(error) }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Motion.Hosting.Picture.Frames.drawn(_:as:) of a function draws the frames`() async {
            // CEILING: the frames are drawn on tasks of a task group.
            Self.record("Motion.Hosting.Picture.Frames.drawn(_: [Ordinal], as: (_ position: Ordinal, _ raster: Raster<Picture::Picture.Pixel>) -> Frame)", expected: 105) {
                do throws(Motion.Hosting.Picture.Frames.Error) { Benchmark.consume(try await Self.framesPicture.drawn(Self.framesPositions, as: { position, _ in position })) } catch {
                    Issue.record(error)
                }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Motion.Hosting.Picture.Frames.drawn(_:as:) of a form draws the frames`() async {
            // CEILING: the frames are drawn on tasks of a task group.
            Self.record("Motion.Hosting.Picture.Frames.drawn(_: [Ordinal], as: Form<Frame>)", expected: 105) {
                do throws(Motion.Hosting.Picture.Frames.Error) { Benchmark.consume(try await Self.framesKeeping.drawn(Self.framesPositions, as: .take)) } catch { Issue.record(error) }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Motion.Hosting.Picture.Frames.rasters(_:) draws the frames`() async {
            // CEILING: the frames are drawn on tasks of a task group.
            Self.record("Motion.Hosting.Picture.Frames.rasters(_:)", expected: 82) {
                do throws(Motion.Hosting.Picture.Frames.Error) { Benchmark.consume(try await Self.framesPicture.rasters(Self.framesPositions)) } catch { Issue.record(error) }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Motion.Hosting.Picture.Frames.sheet(_:columns:gap:fill:) draws the sheet`() async {
            // CEILING: the tiles are drawn on tasks of a task group and laid out.
            Self.record("Motion.Hosting.Picture.Frames.sheet(_:columns:gap:fill:)", expected: 161) {
                do throws(Motion.Hosting.Picture.Frames.Error) { Benchmark.consume(try await Self.framesPicture.sheet(Self.framesPositions, columns: 2)) } catch { Issue.record(error) }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Motion.Hosting.Picture.Frames.key(of:as:) without a store is counted`() async {
            // CEILING: the async call itself, though nothing is keyed without a store.
            Self.record("Motion.Hosting.Picture.Frames.key(of:as:)", expected: 3) {
                do throws(Motion.Hosting.Picture.Frames.Error) { Benchmark.consume(try await Self.framesPicture.key(of: Self.framesPositions, as: .take)) } catch { Issue.record(error) }
            }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.png(_:) writes the PNG`() {
            // CEILING: the image, the encoder's rows and chunks, and the compressor's copy of its input and symbol counts.
            Self.record("Motion.Hosting.Picture.Frames.png(_:)", expected: 34) {
                do throws(W3C.PNG.Image.Error) { Benchmark.consume(try Motion.Hosting.Picture.Frames.png(Self.framesWorking)) } catch { Issue.record(error) }
            }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.shrunk(_:width:height:) makes the smaller raster`() {
            // CEILING: the resampled raster.
            Self.record("Motion.Hosting.Picture.Frames.shrunk(_:width:height:)", expected: 32) { Benchmark.consume(Motion.Hosting.Picture.Frames.shrunk(Self.framesWorking, width: 4, height: 3)) }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.working(_:) writes the bytes`() {
            // CEILING: the head and the bytes.
            Self.record("Motion.Hosting.Picture.Frames.working(_:)", expected: 3) { Benchmark.consume(Motion.Hosting.Picture.Frames.working(Self.framesWorking)) }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.working(_:from:) reads the raster`() {
            // CEILING: the raster's pixels.
            Self.record("Motion.Hosting.Picture.Frames.working(_:from:)", expected: 1) { Benchmark.consume(Motion.Hosting.Picture.Frames.working(Self.framesWorkingBytes, from: 0)) }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.number(_:at:) allocates nothing`() {
            Self.record("Motion.Hosting.Picture.Frames.number(_:at:)", expected: 0) { Benchmark.consume(Motion.Hosting.Picture.Frames.number(Self.framesWorkingBytes, at: 8)) }
        }
    }
#endif

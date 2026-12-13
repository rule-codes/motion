#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Motion_Reel
    import Testing

    extension Allocations {
        static let reelScene = Motion.Scene(rate: .thirty, frames: 3) { _ in 0 }
        static let reelFrame = Motion.Reel<Int>.Frame(position: 0, time: .zero)

        @Test
        func `Motion.Reel.Part.init(keeping:frames:building:) makes the drawing`() {
            // CEILING: the drawing that builds the picture.
            Self.record("Motion.Reel.Part.init(keeping:frames:building:)", expected: 1) {
                Benchmark.consume(Motion.Reel<Int>.Part(keeping: 0, frames: 3, building: { { _, _ in Self.reelPicture } }))
            }
        }

        @Test
        func `Motion.Reel.Part.init(_:frames:building:) makes the drawing`() {
            // CEILING: the drawing and the context of the building.
            Self.record("Motion.Reel.Part.init(_:frames:building:)", expected: 2) {
                Benchmark.consume(Motion.Reel<Int>.Part(0, frames: 3, building: { { _ in Self.reelPicture } }))
            }
        }

        @Test
        func `Motion.Reel.Part.init(_:frames:picture:) makes the drawing`() {
            // CEILING: the drawing and the contexts of the building.
            Self.record("Motion.Reel.Part.init(_:frames:picture:)", expected: 3) { Benchmark.consume(Motion.Reel<Int>.Part(0, frames: 3) { _ in Self.reelPicture }) }
        }

        @Test
        func `Motion.Reel.Part.init(_:scene:building:) makes the drawing`() {
            // CEILING: the drawing and the contexts holding the scene.
            Self.record("Motion.Reel.Part.init(_:scene:building:)", expected: 3) {
                Benchmark.consume(Motion.Reel<Int>.Part(0, scene: Self.reelScene, building: { { _ in Self.reelPicture } }))
            }
        }

        @Test
        func `Motion.Reel.Part.init(_:scene:picture:) makes the drawing`() {
            // CEILING: the drawing and the contexts holding the scene.
            Self.record("Motion.Reel.Part.init(_:scene:picture:)", expected: 4) { Benchmark.consume(Motion.Reel<Int>.Part(0, scene: Self.reelScene) { _ in Self.reelPicture }) }
        }

        @Test
        func `Motion.Reel.Part.picture(_:keeping:) builds the picture`() {
            // CEILING: what is kept and the drawing built.
            Self.record("Motion.Reel.Part.picture(_:keeping:)", expected: 6) {
                do throws(Motion.Reel<Int>.Error) { Benchmark.consume(try Self.reelPart.picture(Self.reelFrame)) } catch { Issue.record(error) }
            }
        }

        @Test
        func `Motion.Reel.Frame.init(position:time:) allocates nothing`() {
            Self.record("Motion.Reel.Frame.init(position:time:)", expected: 0) { Benchmark.consume(Motion.Reel<Int>.Frame(position: 1, time: Self.reelSpan.upperBound)) }
        }

        @Test
        func `Motion.Reel.Place.init(part:key:frame:) allocates nothing`() {
            Self.record("Motion.Reel.Place.init(part:key:frame:)", expected: 0) { Benchmark.consume(Motion.Reel<Int>.Place(part: 0, key: 0, frame: 1)) }
        }
    }
#endif

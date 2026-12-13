#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Motion_Reel
    import Testing
    import Timeline

    extension Allocations {
        static let reelTimeline = Timeline.Layer<@Sendable (Motion.Reel<Int>.Frame) -> Picture>({ _ in Self.reelPicture }, over: reelSpan)

        @Test
        func `Motion.Reel.Layer.init(keeping:over:building:) makes the drawing`() {
            // CEILING: the drawing that builds the picture.
            Self.record("Motion.Reel.Layer.init(keeping:over:building:)", expected: 1) {
                Benchmark.consume(Motion.Reel<Int>.Layer(keeping: 1, over: Self.reelSpan, building: { { _, _ in Self.reelPicture } }))
            }
        }

        @Test
        func `Motion.Reel.Layer.init(_:over:building:) makes the drawing`() {
            // CEILING: the drawing and the context of the building.
            Self.record("Motion.Reel.Layer.init(_:over:building:)", expected: 2) {
                Benchmark.consume(Motion.Reel<Int>.Layer(1, over: Self.reelSpan, building: { { _ in Self.reelPicture } }))
            }
        }

        @Test
        func `Motion.Reel.Layer.init(_:over:content:) makes the drawing`() {
            // CEILING: the drawing and the contexts of the building.
            Self.record("Motion.Reel.Layer.init(_:over:content:)", expected: 3) { Benchmark.consume(Motion.Reel<Int>.Layer(1, over: Self.reelSpan) { _ in Self.reelPicture }) }
        }

        @Test
        func `Motion.Reel.Layer.init(_:_:) makes the drawing`() {
            // CEILING: the drawing and the contexts of the building.
            Self.record("Motion.Reel.Layer.init(_:_:)", expected: 4) { Benchmark.consume(Motion.Reel<Int>.Layer(1, Self.reelTimeline)) }
        }

        @Test
        func `Motion.Reel.Layer.alive(at:) is counted`() {
            // CEILING: comparing Rationals multiplies allocated Integers (rule-codes/rational).
            Self.record("Motion.Reel.Layer.alive(at:)", expected: 2) { Benchmark.consume(Self.reelLayer.alive(at: .zero)) }
        }

        @Test
        func `Motion.Reel.Layer.picture(_:keeping:) builds the picture`() {
            // CEILING: what is kept and the drawing built.
            Self.record("Motion.Reel.Layer.picture(_:keeping:)", expected: 6) {
                do throws(Motion.Reel<Int>.Error) { Benchmark.consume(try Self.reelLayer.picture(Self.reelFrame)) } catch { Issue.record(error) }
            }
        }
    }
#endif

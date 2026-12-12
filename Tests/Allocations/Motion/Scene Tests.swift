#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Motion
    import Testing

    extension Allocations {
        static let scene = Motion.Scene(rate: .thirty, frames: 4) { seconds in seconds < Rational(1) ? 0 : 1 }

        @Test
        func `Motion.Scene.init(rate:frames:state:) allocates nothing`() {
            Self.record("Motion.Scene.init(rate:frames:state:)", expected: 0) { Benchmark.consume(Motion.Scene(rate: .thirty, frames: 4) { _ in 0 }) }
        }

        @Test
        func `Motion.Scene.plan makes the plan`() {
            // CEILING: the states, the shows and the index of states.
            Self.record("Motion.Scene.plan", expected: 185) { Benchmark.consume(Self.scene.plan) }
        }
    }
#endif

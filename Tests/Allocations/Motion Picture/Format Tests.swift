#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Motion_Picture
    import Testing

    extension Allocations {
        static let pictureFormat = Motion.Format(width: 16, height: 9)

        @Test
        func `Motion.Format.size allocates nothing`() {
            Self.record("Motion.Format.size", expected: 0) { Benchmark.consume(Self.pictureFormat.size) }
        }

        @Test
        func `Motion.Format.middle allocates nothing`() {
            Self.record("Motion.Format.middle", expected: 0) { Benchmark.consume(Self.pictureFormat.middle) }
        }

        @Test
        func `Motion.Format.frame allocates nothing`() {
            Self.record("Motion.Format.frame", expected: 0) { Benchmark.consume(Self.pictureFormat.frame) }
        }

        @Test
        func `Motion.Format.foot(_:) allocates nothing`() {
            Self.record("Motion.Format.foot(_:)", expected: 0) { Benchmark.consume(Self.pictureFormat.foot(2)) }
        }

        @Test
        func `Motion.Format.point(at:) allocates nothing`() {
            Self.record("Motion.Format.point(at:)", expected: 0) { Benchmark.consume(Self.pictureFormat.point(at: .init([0.25, 0.75]))) }
        }
    }
#endif

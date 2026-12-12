#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Level
    import Motion
    import Testing

    extension Allocations {
        static let renderPositions: [Ordinal] = [0, 1]

        @Test
        func `Motion.Render.check(_:render:) is counted`() {
            // CEILING: the sequence is iterated through its generic witness, not specialized across the module.
            Self.record("Motion.Render.check(_:render:)", expected: 2) { Benchmark.consume(Motion.Render.check(Self.renderPositions) { _ in Self.takeRaster }) }
        }

        @Test
        func `Motion.Render.check(first:render:) allocates nothing`() {
            Self.record("Motion.Render.check(first:render:)", expected: 0) { Benchmark.consume(Motion.Render.check(first: 2) { _ in Self.takeRaster }) }
        }

        @Test
        func `Motion.Render.Comparison.init(_:_:) compares the renders`() {
            // CEILING: both sequences are iterated through their generic witnesses, not specialized across the module.
            Self.record("Motion.Render.Comparison.init(_:_:)", expected: 4) { Benchmark.consume(Motion.Render.Comparison(Self.takeRasters, Self.takeRasters)) }
        }

        @Test
        func `Motion.Render.Comparison.Lowest.init(frame:psnr:) allocates nothing`() {
            Self.record("Motion.Render.Comparison.Lowest.init(frame:psnr:)", expected: 0) { Benchmark.consume(Motion.Render.Comparison.Lowest(frame: 1, psnr: Level.Power.amount(30.0))) }
        }
    }
#endif

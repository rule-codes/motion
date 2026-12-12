#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Motion
    import Testing

    extension Allocations {
        @Test
        func `Motion.Review.Change.init(from:to:tile:) measures the tiles`() {
            // CEILING: the raster of tile means.
            Self.record("Motion.Review.Change.init(from:to:tile:)", expected: 1) { Benchmark.consume(Motion.Review.Change(from: Self.takeRaster, to: Self.takeOther, tile: 2)) }
        }
    }
#endif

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

        @Test
        func `Motion.Review.changes(of:tile:) measures each frame against the one before`() {
            // CEILING: the changes, and the raster of tile means of the one pair.
            Self.record("Motion.Review.changes(of:tile:)", expected: 2) {
                do throws(Motion.Take.Error) { Benchmark.consume(try Motion.Review.changes(of: Self.take, tile: 2)) } catch { Issue.record(error) }
            }
        }
    }
#endif

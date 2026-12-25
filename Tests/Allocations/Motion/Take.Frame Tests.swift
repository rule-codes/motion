#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Motion
    import Testing

    extension Allocations {
        @Test
        func `Motion.Take.Frame.init(_:) digests the raster`() {
            Self.record("Motion.Take.Frame.init(_:)", expected: 0) { Benchmark.consume(Motion.Take.Frame(Self.takeRaster)) }
        }

        @Test
        func `Motion.Take.Frame.init(compressing:) compresses the raster`() {
            // CEILING: the compressed bytes; the compressor copies its input and counts the symbols to write the smallest of three block forms.
            Self.record("Motion.Take.Frame.init(compressing:)", expected: 9) { Benchmark.consume(Motion.Take.Frame(compressing: Self.takeRaster)) }
        }

        @Test
        func `Motion.Take.Frame.init(width:height:compressed:) checks the bytes`() {
            // CEILING: the raster inflated to check the digest.
            Self.record("Motion.Take.Frame.init(width:height:compressed:)", expected: 4) {
                do throws(Motion.Take.Error) { Benchmark.consume(try Motion.Take.Frame(width: 4, height: 2, compressed: Self.takeCompressedFrame.compressed!)) } catch { Issue.record(error) }
            }
        }

        @Test
        func `Motion.Take.Frame.raster() allocates nothing`() {
            Self.record("Motion.Take.Frame.raster()", expected: 0) { do throws(Motion.Take.Error) { Benchmark.consume(try Self.takeFrame.raster()) } catch { Issue.record(error) } }
        }

        @Test
        func `Motion.Take.Frame.held allocates nothing`() {
            Self.record("Motion.Take.Frame.held", expected: 0) { Benchmark.consume(Self.takeFrame.held) }
        }

        @Test
        func `Motion.Take.Frame.compressed allocates nothing`() {
            Self.record("Motion.Take.Frame.compressed", expected: 0) { Benchmark.consume(Self.takeCompressedFrame.compressed) }
        }

        @Test
        func `Motion.Take.Frame.== allocates nothing`() {
            Self.record("Motion.Take.Frame.==(_:_:)", expected: 0) { Benchmark.consume(Self.takeFrame == Self.takeCompressedFrame) }
        }

        @Test
        func `Motion.Take.Frame.hash(into:) allocates nothing`() {
            Self.record("Motion.Take.Frame.hash(into:)", expected: 0) {
                var hasher = Hasher()
                Self.takeFrame.hash(into: &hasher)
                Benchmark.consume(hasher.finalize())
            }
        }
    }
#endif

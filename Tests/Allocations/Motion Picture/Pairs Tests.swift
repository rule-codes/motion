#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Motion_Picture
    import Testing

    extension Allocations {
        static let pairsTime = Rational(1)
        static let pairs = Motion.Pairs(width: 4, height: 2, columns: 2, gap: 1)
        static let pairsPairs = [Motion.Pairs.Pair(time: .zero, reference: pictureRaster, other: nil)]

        @Test
        func `Motion.Pairs.init(width:height:columns:gap:fill:label:) allocates nothing`() {
            Self.record("Motion.Pairs.init(width:height:columns:gap:fill:label:)", expected: 0) { Benchmark.consume(Motion.Pairs(width: 4, height: 2)) }
        }

        @Test
        func `Motion.Pairs.Pair.init(time:reference:other:) allocates nothing`() {
            Self.record("Motion.Pairs.Pair.init(time:reference:other:)", expected: 0) { Benchmark.consume(Motion.Pairs.Pair(time: Self.pairsTime, reference: Self.pictureRaster, other: nil)) }
        }

        @Test
        func `Motion.Pairs.Label.init(font:size:color:) allocates nothing`() {
            Self.record("Motion.Pairs.Label.init(font:size:color:)", expected: 0) { Benchmark.consume(Motion.Pairs.Label(font: Self.pictureCoded)) }
        }

        @Test
        func `Motion.Pairs.instants(every:before:count:) makes the sheets of instants`() {
            // CEILING: the instants and each sheet's array.
            Self.record("Motion.Pairs.instants(every:before:count:)", expected: 67) { Benchmark.consume(Motion.Pairs.instants(every: Rational(1), before: Rational(4), count: 2)) }
        }

        @Test
        func `Motion.Pairs.sheet(_:renderer:) lays out the pairs`() {
            // CEILING: each frame resampled, each pair tiled, and the sheet.
            Self.record("Motion.Pairs.sheet(_:renderer:)", expected: 31) { do throws(Motion.Pairs.Error) { Benchmark.consume(try Self.pairs.sheet(Self.pairsPairs)) } catch { Issue.record(error) } }
        }

        @Test
        func `Motion.Pairs.png(_:renderer:) writes the sheet`() {
            // CEILING: the sheet, the image, the encoder's rows and chunks, and the compressor's copy of its input and symbol counts.
            Self.record("Motion.Pairs.png(_:renderer:)", expected: 61) { do throws(Motion.Pairs.Error) { Benchmark.consume(try Self.pairs.png(Self.pairsPairs)) } catch { Issue.record(error) } }
        }
    }
#endif

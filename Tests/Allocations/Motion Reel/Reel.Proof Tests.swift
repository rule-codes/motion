#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Motion_Reel
    import Testing

    extension Allocations {
        static let reelPictures: [String: Picture] = ["mark": reelPicture]
        static let reelPrinted: [String: [Byte]] = ["sheet": [Byte(bitPattern: 1)]]

        @Test
        func `Motion.Reel.Proof.init(sheets:stills:pictures:) allocates nothing`() {
            Self.record("Motion.Reel.Proof.init(sheets:stills:pictures:)", expected: 0) {
                Benchmark.consume(Motion.Reel<Int>.Proof(sheets: Self.reelProof.sheets, stills: Self.reelPositions, pictures: Self.reelPictures))
            }
        }

        @Test
        func `Motion.Reel.Proof.overview(of:) of a count lists the frames`() {
            // CEILING: the frames, the frames shown, the stills and the sheet.
            Self.record("Motion.Reel.Proof.overview(of: Cardinal)", expected: 7) { Benchmark.consume(Motion.Reel<Int>.Proof.overview(of: Cardinal(5))) }
        }

        @Test
        func `Motion.Reel.Proof.overview(of:) of frames lists the frames`() {
            // CEILING: the frames shown, the stills and the sheet.
            Self.record("Motion.Reel.Proof.overview(of: [Ordinal])", expected: 7) { Benchmark.consume(Motion.Reel<Int>.Proof.overview(of: Self.reelPositions)) }
        }

        @Test
        func `Motion.Reel.Sheet.init(_:frames:columns:gap:fill:) allocates nothing`() {
            Self.record("Motion.Reel.Sheet.init(_:frames:columns:gap:fill:)", expected: 0) { Benchmark.consume(Motion.Reel<Int>.Sheet(frames: Self.reelPositions, columns: 2)) }
        }

        @Test
        func `Motion.Reel.Prints.init(sheets:stills:pictures:) allocates nothing`() {
            Self.record("Motion.Reel.Prints.init(sheets:stills:pictures:)", expected: 0) { Benchmark.consume(Motion.Reel<Int>.Prints(sheets: Self.reelPrinted, stills: [:])) }
        }
    }
#endif

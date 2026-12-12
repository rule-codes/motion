#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Motion_Preview
    import Testing

    extension Allocations {
        static let previewMark = Motion.Preview.Film.Mark("open", at: 0)
        static let previewMarks = [previewMark, Motion.Preview.Film.Mark("close", at: 6)]
        static let previewFilm = Motion.Preview.Film(width: 16, height: 9, rate: .thirty, frames: 12, marks: previewMarks, attention: 3) { _ in nil }

        @Test
        func `Motion.Preview.Film.init(width:height:rate:frames:marks:attention:frame:) sorts the marks`() {
            // CEILING: the marks sorted into a new array, and the closure's context.
            Self.record("Motion.Preview.Film.init(width:height:rate:frames:marks:attention:frame:)", expected: 3) {
                Benchmark.consume(Motion.Preview.Film(width: 16, height: 9, rate: .thirty, frames: 12, marks: Self.previewMarks) { _ in nil })
            }
        }

        @Test
        func `Motion.Preview.Film.Mark.init(_:at:) allocates nothing`() {
            Self.record("Motion.Preview.Film.Mark.init(_:at:)", expected: 0) { Benchmark.consume(Motion.Preview.Film.Mark("open", at: 2)) }
        }

        @Test
        func `Motion.Preview.Film.Cell.init(mark:x:width:) allocates nothing`() {
            Self.record("Motion.Preview.Film.Cell.init(mark:x:width:)", expected: 0) { Benchmark.consume(Motion.Preview.Film.Cell(mark: Self.previewMark, x: 0, width: 10)) }
        }

        @Test
        func `Motion.Preview.Film.last allocates nothing`() {
            Self.record("Motion.Preview.Film.last", expected: 0) { Benchmark.consume(Self.previewFilm.last) }
        }

        @Test
        func `Motion.Preview.Film.clamped(_:) allocates nothing`() {
            Self.record("Motion.Preview.Film.clamped(_:)", expected: 0) { Benchmark.consume(Self.previewFilm.clamped(20)) }
        }

        @Test
        func `Motion.Preview.Film.landing(from:) allocates nothing`() {
            Self.record("Motion.Preview.Film.landing(from:)", expected: 0) { Benchmark.consume(Self.previewFilm.landing(from: 5)) }
        }

        @Test
        func `Motion.Preview.Film.shown(after:from:) is counted`() {
            // CEILING: the elapsed time is turned into a Rational and found by the rate in allocated Integer arithmetic (rule-codes/rate).
            Self.record("Motion.Preview.Film.shown(after:from:)", expected: 41) { Benchmark.consume(Self.previewFilm.shown(after: .milliseconds(250), from: 2)) }
        }

        @Test
        func `Motion.Preview.Film.mark(of:) allocates nothing`() {
            Self.record("Motion.Preview.Film.mark(of:)", expected: 0) { Benchmark.consume(Self.previewFilm.mark(of: 7)) }
        }

        @Test
        func `Motion.Preview.Film.mark(before:) allocates nothing`() {
            Self.record("Motion.Preview.Film.mark(before:)", expected: 0) { Benchmark.consume(Self.previewFilm.mark(before: 7)) }
        }

        @Test
        func `Motion.Preview.Film.mark(after:) allocates nothing`() {
            Self.record("Motion.Preview.Film.mark(after:)", expected: 0) { Benchmark.consume(Self.previewFilm.mark(after: 2)) }
        }

        @Test
        func `Motion.Preview.Film.cells(across:) makes the cells`() {
            // CEILING: the marks shown and the cells.
            Self.record("Motion.Preview.Film.cells(across:)", expected: 4) { Benchmark.consume(Self.previewFilm.cells(across: 400)) }
        }

        @Test
        func `Motion.Preview.Film.x(of:across:) allocates nothing`() {
            Self.record("Motion.Preview.Film.x(of:across:)", expected: 0) { Benchmark.consume(Self.previewFilm.x(of: 4, across: 400)) }
        }

        @Test
        func `Motion.Preview.Film.position(at:across:) allocates nothing`() {
            Self.record("Motion.Preview.Film.position(at:across:)", expected: 0) { Benchmark.consume(Self.previewFilm.position(at: 120, across: 400)) }
        }

        @Test
        func `Motion.Preview.Film.readout(at:) writes the readout`() {
            // CEILING: the place, the time and the joined string.
            Self.record("Motion.Preview.Film.readout(at:)", expected: 47) { Benchmark.consume(Self.previewFilm.readout(at: 7)) }
        }
    }
#endif

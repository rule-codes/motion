#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Motion
    import Testing

    extension Allocations {
        @Test
        func `Motion.Take.Writer.init(rate:) allocates nothing`() {
            Self.record("Motion.Take.Writer.init(rate:)", expected: 0) { do throws(Motion.Take.Error) { Benchmark.consume(try Motion.Take.Writer(rate: .thirty)) } catch { Issue.record(error) } }
        }

        @Test
        func `Motion.Take.Writer.append(_:) writes a frame`() {
            // CEILING: the copied writer's index and kept digests grow, and the bytes are returned.
            Self.record("Motion.Take.Writer.append(_:)", expected: 1) {
                var writer = Self.takeWriter
                do throws(Motion.Take.Error) { Benchmark.consume(try writer.append(Self.takeCompressedFrame)) } catch { Issue.record(error) }
            }
        }

        @Test
        func `Motion.Take.Writer.count allocates nothing`() {
            Self.record("Motion.Take.Writer.count", expected: 0) { Benchmark.consume(Self.takeWriter.count) }
        }

        @Test
        func `Motion.Take.Writer.tail() writes the index and foot`() {
            // CEILING: the index, the foot and the bytes returned.
            Self.record("Motion.Take.Writer.tail()", expected: 10) { Benchmark.consume(Self.takeWriter.tail()) }
        }

        @Test
        func `Motion.Take.Writer.take(reading:) makes the take`() {
            // CEILING: the frames' array of the take.
            Self.record("Motion.Take.Writer.take(reading:)", expected: 2) { Benchmark.consume(Self.takeWriter.take(reading: { _, _ in [] })) }
        }

        @Test
        func `Motion.Take.init(length:reading:) reads the head and index`() {
            // CEILING: the head and index read and the frames' array.
            Self.record("Motion.Take.init(length:reading:)", expected: 18) {
                do throws(Motion.Take.Error) {
                    Benchmark.consume(
                        try Motion.Take(length: UInt64(Self.takeWritten.count)) { (offset: UInt64, count: Int) throws(Motion.Take.Error) -> [Byte] in
                            let start = Int(offset)
                            return Array(Self.takeWritten[start..<Swift.min(start + count, Self.takeWritten.count)])
                        }
                    )
                } catch {
                    Issue.record(error)
                }
            }
        }
    }
#endif

#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Motion
    import Testing

    extension Allocations {
        static let takeRaster: Raster<Pixel.BGRA> = {
            do throws(Pixel.BGRA.Error) { return try Raster<Pixel.BGRA>(width: 4, height: 2, bytes: [UInt8](repeating: 255, count: 32)) } catch { preconditionFailure("\(error)") }
        }()
        static let takeOther: Raster<Pixel.BGRA> = {
            do throws(Pixel.BGRA.Error) { return try Raster<Pixel.BGRA>(width: 4, height: 2, bytes: [UInt8](repeating: 128, count: 32)) } catch { preconditionFailure("\(error)") }
        }()
        static let takeRasters = [takeRaster, takeOther]
        static let takeFrame = Motion.Take.Frame(takeRaster)
        static let takeCompressedFrame = Motion.Take.Frame(compressing: takeRaster)
        static let takeFrames = [takeFrame, Motion.Take.Frame(takeOther)]
        static let take: Motion.Take = {
            do throws(Motion.Take.Error) { return try Motion.Take(takeFrames, rate: .thirty) } catch { preconditionFailure("\(error)") }
        }()
        static let takeInstant = Rate.thirty.centre(of: 1)
        static let takeWritten: [Byte] = {
            do throws(Motion.Take.Error) { return try take.written() } catch { preconditionFailure("\(error)") }
        }()
        static let takeWriter: Motion.Take.Writer = {
            do throws(Motion.Take.Error) {
                var writer = try Motion.Take.Writer(rate: .thirty)
                _ = try writer.append(takeFrame)
                return writer
            } catch {
                preconditionFailure("\(error)")
            }
        }()

        @Test
        func `Motion.Take.init(_:rate:) of frames allocates nothing`() {
            Self.record("Motion.Take.init(_: [Frame], rate: Rate)", expected: 0) {
                do throws(Motion.Take.Error) { Benchmark.consume(try Motion.Take(Self.takeFrames, rate: .thirty)) } catch { Issue.record(error) }
            }
        }

        @Test
        func `Motion.Take.init(_:rate:) of rasters makes the frames`() {
            // CEILING: the frames' array, and each raster's digest.
            Self.record("Motion.Take.init(_: [Raster<Pixel.BGRA>], rate: Rate)", expected: 1) {
                do throws(Motion.Take.Error) { Benchmark.consume(try Motion.Take(Self.takeRasters, rate: .thirty)) } catch { Issue.record(error) }
            }
        }

        @Test
        func `Motion.Take.position(at:outside:) is counted`() {
            // CEILING: the rate finds the frame in Rational and Integer arithmetic, whose values are allocated (rule-codes/rate).
            Self.record("Motion.Take.position(at:outside:)", expected: 19) { Benchmark.consume(Self.take.position(at: Self.takeInstant, outside: .extend)) }
        }

        @Test
        func `Motion.Take.frame(at:outside:) is counted`() {
            // CEILING: the rate finds the frame in Rational and Integer arithmetic, whose values are allocated (rule-codes/rate).
            Self.record("Motion.Take.frame(at:outside:)", expected: 19) { Benchmark.consume(Self.take.frame(at: Self.takeInstant)) }
        }

        @Test
        func `Motion.Take.written() writes the bytes`() {
            // CEILING: the written bytes, the writer's index and each frame's compressed pixels, 9 allocations a frame.
            Self.record("Motion.Take.written()", expected: 38) { do throws(Motion.Take.Error) { Benchmark.consume(try Self.take.written()) } catch { Issue.record(error) } }
        }

        @Test
        func `Motion.Take.init(written:) reads the head and index`() {
            // CEILING: the frames' array and the head and index read.
            Self.record("Motion.Take.init(written:)", expected: 18) { do throws(Motion.Take.Error) { Benchmark.consume(try Motion.Take(written: Self.takeWritten)) } catch { Issue.record(error) } }
        }
    }
#endif

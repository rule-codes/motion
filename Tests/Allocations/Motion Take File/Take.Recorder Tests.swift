#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import File_System
    import Motion
    import Motion_Take_File
    import Testing

    extension Allocations {
        static let recorderRaster: Raster<Pixel.BGRA> = {
            do throws(Pixel.BGRA.Error) { return try Raster<Pixel.BGRA>(width: 4, height: 2, bytes: [UInt8](repeating: 255, count: 32)) } catch { preconditionFailure("\(error)") }
        }()
        static let recorderFrame = Motion.Take.Frame(recorderRaster)
        static let recorderTake: Motion.Take = {
            do throws(Motion.Take.Error) { return try Motion.Take([recorderFrame, recorderFrame], rate: .thirty) } catch { preconditionFailure("\(error)") }
        }()
        static let recorderPath: File.Path = {
            do throws(Path.Error) { return try File.Path(validating: "/tmp/motion-allocations-recorder.take") } catch { preconditionFailure("\(error)") }
        }()
        static let recorderReadPath: File.Path = {
            do throws(Path.Error) { return try File.Path(validating: "/tmp/motion-allocations-read.take") } catch { preconditionFailure("\(error)") }
        }()
        static let recorderWritten: File.Path = {
            do throws(Motion.Take.Recorder.Error) {
                _ = try recorderTake.write(to: recorderReadPath)
                return recorderReadPath
            } catch {
                preconditionFailure("\(error)")
            }
        }()
        // SAFETY: the counted suite is serialized, so one test at a time appends to this recorder.
        nonisolated(unsafe) static let recorder: Motion.Take.Recorder = {
            do throws(Motion.Take.Recorder.Error) {
                let recorder = try Motion.Take.Recorder(to: recorderPath, rate: .thirty)
                try recorder.append(recorderFrame)
                return recorder
            } catch {
                preconditionFailure("\(error)")
            }
        }()

        @Test
        func `Motion.Take.Recorder.init(to:rate:) opens the file`() {
            // CEILING: the recorder, its streaming context and the hidden file's path; it is let go of and cleaned up.
            Self.record("Motion.Take.Recorder.init(to:rate:)", expected: 13) {
                do throws(Motion.Take.Recorder.Error) { Benchmark.consume(try Motion.Take.Recorder(to: Self.recorderPath, rate: .thirty)) } catch { Issue.record(error) }
            }
        }

        @Test
        func `Motion.Take.Recorder.append(_:) of a frame written before writes nothing`() {
            // CEILING: the index entry of the frame grows the writer's entries.
            Self.record("Motion.Take.Recorder.append(_: Motion.Take.Frame)", expected: 3) {
                do throws(Motion.Take.Recorder.Error) { Benchmark.consume(try Self.recorder.append(Self.recorderFrame)) } catch { Issue.record(error) }
            }
        }

        @Test
        func `Motion.Take.Recorder.append(_:) of a raster written before writes nothing`() {
            // CEILING: the index entry of the frame grows the writer's entries.
            Self.record("Motion.Take.Recorder.append(_: Raster<Pixel.BGRA>)", expected: 3) {
                do throws(Motion.Take.Recorder.Error) { Benchmark.consume(try Self.recorder.append(Self.recorderRaster)) } catch { Issue.record(error) }
            }
        }

        @Test
        func `Motion.Take.Recorder.count allocates nothing`() {
            Self.record("Motion.Take.Recorder.count", expected: 0) { Benchmark.consume(Self.recorder.count) }
        }

        @Test
        func `Motion.Take.Recorder.finish() puts a new recording in place`() {
            // CEILING: a fresh recorder opened, a frame written, the index and the take read back.
            Self.record("Motion.Take.Recorder.finish()", expected: 35) {
                do throws(Motion.Take.Recorder.Error) {
                    let recorder = try Motion.Take.Recorder(to: Self.recorderPath, rate: .thirty)
                    try recorder.append(Self.recorderFrame)
                    Benchmark.consume(try recorder.finish())
                } catch {
                    Issue.record(error)
                }
            }
        }

        @Test
        func `Motion.Take.write(to:) writes the file`() {
            // CEILING: the recorder, the file, the index and the take read back.
            Self.record("Motion.Take.write(to:)", expected: 38) {
                do throws(Motion.Take.Recorder.Error) { Benchmark.consume(try Self.recorderTake.write(to: Self.recorderPath)) } catch { Issue.record(error) }
            }
        }

        @Test
        func `Motion.Take.init(reading:) reads the head and index`() {
            // CEILING: the file's stat, the head and index read and the frames' array.
            Self.record("Motion.Take.init(reading:)", expected: 21) { do throws(Motion.Take.Error) { Benchmark.consume(try Motion.Take(reading: Self.recorderWritten)) } catch { Issue.record(error) } }
        }
    }
#endif

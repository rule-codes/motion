#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import File_System
    import Motion
    import Motion_Take_File
    import Testing

    extension Allocations {
        static let recorderRaster = try! Raster<Pixel.BGRA>(width: 4, height: 2, bytes: [UInt8](repeating: 255, count: 32))
        static let recorderFrame = Motion.Take.Frame(recorderRaster)
        static let recorderTake = try! Motion.Take([recorderFrame, recorderFrame], rate: .thirty)
        static let recorderPath = try! File.Path(validating: "/tmp/motion-allocations-recorder.take")
        static let recorderWritten: File.Path = {
            let path = try! File.Path(validating: "/tmp/motion-allocations-read.take")
            _ = try! recorderTake.write(to: path)
            return path
        }()
        nonisolated(unsafe) static let recorder: Motion.Take.Recorder = {
            let recorder = try! Motion.Take.Recorder(to: recorderPath, rate: .thirty)
            try! recorder.append(recorderFrame)
            return recorder
        }()

        @Test
        func `Motion.Take.Recorder.init(to:rate:) opens the file`() {
            // CEILING: the recorder, its streaming context and the hidden file's path; it is let go of and cleaned up.
            Self.record("Motion.Take.Recorder.init(to:rate:)", expected: 13) { Benchmark.consume(try? Motion.Take.Recorder(to: Self.recorderPath, rate: .thirty)) }
        }

        @Test
        func `Motion.Take.Recorder.append(_:) of a frame written before writes nothing`() {
            // CEILING: the index entry of the frame grows the writer's entries.
            Self.record("Motion.Take.Recorder.append(_:)", expected: 3) { Benchmark.consume(try? Self.recorder.append(Self.recorderFrame)) }
        }

        @Test
        func `Motion.Take.Recorder.append(_:) of a raster written before writes nothing`() {
            // CEILING: the index entry of the frame grows the writer's entries.
            Self.record("Motion.Take.Recorder.append(_:)", expected: 3) { Benchmark.consume(try? Self.recorder.append(Self.recorderRaster)) }
        }

        @Test
        func `Motion.Take.Recorder.count allocates nothing`() {
            Self.record("Motion.Take.Recorder.count", expected: 0) { Benchmark.consume(Self.recorder.count) }
        }

        @Test
        func `Motion.Take.Recorder.finish() puts a new recording in place`() {
            // CEILING: a fresh recorder opened, a frame written, the index and the take read back.
            Self.record("Motion.Take.Recorder.finish()", expected: 35) {
                let recorder = try? Motion.Take.Recorder(to: Self.recorderPath, rate: .thirty)
                try? recorder?.append(Self.recorderFrame)
                Benchmark.consume(try? recorder?.finish())
            }
        }

        @Test
        func `Motion.Take.write(to:) writes the file`() {
            // CEILING: the recorder, the file, the index and the take read back.
            Self.record("Motion.Take.write(to:)", expected: 38) { Benchmark.consume(try? Self.recorderTake.write(to: Self.recorderPath)) }
        }

        @Test
        func `Motion.Take.init(reading:) reads the head and index`() {
            // CEILING: the file's stat, the head and index read and the frames' array.
            Self.record("Motion.Take.init(reading:)", expected: 21) { Benchmark.consume(try? Motion.Take(reading: Self.recorderWritten)) }
        }
    }
#endif

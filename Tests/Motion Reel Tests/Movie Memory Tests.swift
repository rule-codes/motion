#if MOTION_MEASURE_MEMORY && Timeline && Metal && canImport(Metal) && canImport(AVFoundation)
    import Darwin
    import Dispatch
    import File_Cache
    import File_System
    import Foundation
    import Metal
    import Motion
    import Motion_AVFoundation
    import Motion_Picture
    import Motion_Reel_Metal
    import Picture
    import Picture_Metal
    import Picture_Store
    import Synchronization
    import Testing

    @Suite(.serialized, .scratch) struct `Movie Memory Tests` {
        struct Sample {
            var frame: Int
            var bytes: UInt64
        }

        final class Sampler: Sendable {
            // SAFETY: a Mutex, not an actor: the timer's queue writes and the test reads, both synchronously.
            let state = Mutex<(frame: Int, samples: [Sample])>((0, []))

            func ask(_ frame: Int) {
                state.withLock { $0.frame = frame }
            }

            func take() {
                let bytes = `Movie Memory Tests`.footprint()
                state.withLock { $0.samples.append(Sample(frame: $0.frame, bytes: bytes)) }
            }
        }

        static func footprint() -> UInt64 {
            var usage = rusage_info_v4()
            let status = unsafe withUnsafeMutablePointer(to: &usage) { pointer in
                unsafe pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { rebound in
                    unsafe proc_pid_rusage(getpid(), RUSAGE_INFO_V4, rebound)
                }
            }
            return status == 0 ? usage.ri_phys_footprint : 0
        }

        static func trace(at frame: Int) throws {
            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(filePath: "/usr/bin/vmmap")
            process.arguments = ["--summary", "\(getpid())"]
            process.standardOutput = pipe
            process.standardError = pipe
            try process.run()
            let output = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            print("TRACE at frame \(frame), vmmap exit \(process.terminationStatus)")
            print(Swift.String(decoding: output, as: UTF8.self))
        }

        static func megabytes(_ bytes: UInt64) -> UInt64 {
            bytes / 1_000_000
        }

        static func median(_ samples: some Swift.Sequence<Sample>) -> UInt64 {
            let sorted = samples.map(\.bytes).sorted()
            return sorted.isEmpty ? 0 : megabytes(sorted[sorted.count / 2])
        }

        static func peak(_ samples: some Swift.Sequence<Sample>) -> UInt64 {
            megabytes(samples.map(\.bytes).max() ?? 0)
        }

        @Sendable static func picture(_ position: Ordinal) -> Picture {
            let step = Int(bitPattern: position)
            let across = Double(step % 1700)
            let row = Double(step / 1700)
            var moved = Drawn.still
            moved.placement = Matrix<3, 3, Double>(Picture.Transform(rows: [[1, 0, across], [0, 1, 600]])).multiplied(by: moved.placement)
            return [
                Drawn.rectangle(0, 0, 1920, 1080, Picture.Color(red: 0.96, green: 0.94, blue: 0.9)),
                Drawn.square(100, 100, 400, .image(Drawn.still)),
                Drawn.square(across, 620, 120, .image(moved)),
                Drawn.rectangle(40 + across, 40 + row * 140, 180, 120, Picture.Color(red: 0.85, green: 0.35, blue: 0.2, alpha: 0.8)),
                .layer(.init([Drawn.rectangle(1800 - across, 800, 160, 200, Picture.Color(red: 0.2, green: 0.7, blue: 0.4))], effects: [.blur(.init(deviation: 6))])),
            ]
        }

        static func measure(frames count: Int) async throws {
            let device = try #require(MTLCreateSystemDefaultDevice(), "this Mac has no Metal device")
            let context = try #require(Picture.Renderer.Metal.Owner(), "the Metal renderer did not start")
            let store = Picture.Store(File.Cache(File.Directory(try File.Path(validating: Scratch.path()))), edition: Picture.Renderer.Metal.edition)
            let format = Motion.Format.wide
            var frames = Motion.Hosting.Picture.Frames(width: format.width, height: format.height, over: .white, picture: Self.picture)
            frames.store = store
            let drawing = frames.buffers(through: context, first: Cardinal(UInt(count)))
            let sampler = Sampler()
            let timer = DispatchSource.makeTimerSource(queue: DispatchQueue(label: "motion-memory"))
            timer.schedule(deadline: .now(), repeating: .milliseconds(200))
            timer.setEventHandler { sampler.take() }
            timer.resume()
            defer { timer.cancel() }
            let movie = Scratch.url(".mp4")
            let began = ContinuousClock.now
            try await Motion.Encoding(format).write(
                Cardinal(UInt(count)),
                frames: { position in
                    let place = Int(bitPattern: position)
                    sampler.ask(place)
                    do throws(any Swift.Error) {
                        if place == count / 2 || place == count * 5 / 6 { try Self.trace(at: place) }
                        return try await drawing.frame(at: position)
                    } catch {
                        Issue.record(error)
                        return nil
                    }
                },
                to: movie.file
            )
            await drawing.kept()
            let elapsed = ContinuousClock.now - began
            timer.cancel()
            let samples = sampler.state.withLock { $0.samples }
            let first = samples.filter { $0.frame < count / 3 }
            let middle = samples.filter { $0.frame >= count / 3 && $0.frame < count * 2 / 3 }
            let last = samples.filter { $0.frame >= count * 2 / 3 }
            let size = try movie.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            print("MEMORY device \(device.name), \(ProcessInfo.processInfo.activeProcessorCount) processors, \(Self.megabytes(ProcessInfo.processInfo.physicalMemory)) MB of memory")
            print("MEMORY frames \(count), samples \(samples.count), elapsed \(elapsed), movie \(size) bytes")
            print("MEMORY frames \(count), peak MB \(Self.peak(samples)), last third peak MB \(Self.peak(last))")
            print("MEMORY frames \(count), median MB by third \(Self.median(first)) \(Self.median(middle)) \(Self.median(last))")
            #expect(size > 0)
        }

        @Test(.timeLimit(.minutes(45))) func `the movie of 2500 frames`() async throws {
            try await Self.measure(frames: 2500)
        }

        @Test(.timeLimit(.minutes(45))) func `the movie of 5000 frames`() async throws {
            try await Self.measure(frames: 5000)
        }
    }
#endif

#if Encoding && canImport(AVFoundation)
    import AVFoundation
    import Clock_Concurrency
    import Dispatch
    import Thread
    import Foundation
    import Motion
    import Test_Apple
    import Standard_Library_Extensions_Test_Support
    import Testing

    @testable import Motion_AVFoundation

    extension `Encoding Tests` {
        @Suite(.hang, .deadline(.seconds(180))) struct `Pool Tests` {
            static func block(_ semaphore: DispatchSemaphore) {
                semaphore.wait()
            }

            static func signalled(_ semaphore: DispatchSemaphore) -> Bool {
                semaphore.wait(timeout: .now()) == .success
            }

            static func all(_ signals: DispatchSemaphore, _ count: Int) -> Int {
                for _ in 0..<count { signals.wait() }
                return count
            }

            static func busy<Outcome: Sendable>(
                _ work: @escaping @Sendable () async -> (any Swift.Error)?,
                waiting: @escaping @Sendable (DispatchSemaphore) async -> Outcome
            ) async -> (blocked: Int, outcome: Outcome, failure: (any Swift.Error)?) {
                await withTaskExecutorPreference(Thread::Thread.Executor()) {
                    let width = ProcessInfo.processInfo.activeProcessorCount
                    let (arrived, release, done) = (DispatchSemaphore(value: 0), DispatchSemaphore(value: 0), DispatchSemaphore(value: 0))
                    return await withDiscardingTaskGroup { group in
                        for _ in 0..<width {
                            group.addTask(executorPreference: globalConcurrentExecutor) {
                                arrived.signal()
                                Self.block(release)
                            }
                        }
                        let blocked = Self.all(arrived, width)
                        let worker = Task(executorPreference: Thread::Thread.Executor()) {
                            let failure = await work()
                            done.signal()
                            return failure
                        }
                        let outcome = await waiting(done)
                        for _ in 0..<width { release.signal() }
                        return (blocked, outcome, await worker.value)
                    }
                }
            }

            @Test func `a read whose samples cannot come while every thread of the pool is busy ends at its limit`() async throws {
                let movie = try await `Encoding Tests`.written(rate: .thirty)
                let run = await Self.busy { () async -> (any Swift.Error)? in
                    do throws(any Swift.Error) {
                        try await Motion.Encoding.Wait.$limit.withValue(.seconds(1)) {
                            _ = try await Motion.Encoding.read(movie.file) { _, _ in }
                        }
                        return nil
                    } catch {
                        return error
                    }
                } waiting: { done in
                    Self.block(done)
                }
                #expect(run.blocked == ProcessInfo.processInfo.activeProcessorCount)
                #expect(
                    { if case .unanswered = run.failure as? Motion.Encoding.Error { true } else { false } }(),
                    "\(Swift.String(describing: run.failure))"
                )
            }

            @Test func `a limit fires on time while every thread of the pool is busy`() async {
                let held = DispatchSemaphore(value: 0)
                let clock = Armed()
                let run = await Self.busy { () async -> (any Swift.Error)? in
                    do throws(any Swift.Error) {
                        try await Motion.Encoding.Wait.$clock.withValue(clock) {
                            try await Motion.Encoding.Wait.$limit.withValue(.milliseconds(200)) {
                                _ = try await Motion.Encoding.Wait.answer("a sample", on: Thread::Thread.Executor()) {
                                    Self.block(held)
                                    return 7
                                }
                            }
                        }
                        return nil
                    } catch {
                        return error
                    }
                } waiting: { done in
                    _ = await clock.begun.first { _ in true }
                    await clock.base.advance(by: .milliseconds(199))
                    let early = Self.signalled(done)
                    await clock.base.advance(by: .milliseconds(1))
                    Self.block(done)
                    return early
                }
                held.signal()
                #expect(run.blocked == ProcessInfo.processInfo.activeProcessorCount)
                #expect(!run.outcome, "the limit fired before the clock reached it")
                #expect(run.failure.map { "\($0)" } == "\(Motion.Encoding.Error.unanswered("a sample did not come within 0.2 seconds"))")
            }

            @Test func `more reads at once than the machine has processors, beside a write, all end within the limit`() async throws {
                let movie = try await `Encoding Tests`.written(rate: .thirty, frames: 30)
                let output = Scratch.url(".mp4")
                let reads = ProcessInfo.processInfo.activeProcessorCount + 2
                try await withThrowingTaskGroup(of: Cardinal.self) { group in
                    for _ in (0..<reads) {
                        group.addTask { try await Motion.Encoding.read(movie.file) { _, _ in } }
                    }
                    group.addTask {
                        try await Motion.Encoding(Motion.Format(width: 320, height: 180, rate: .thirty)).write(frames: 30, to: output.file) { position in
                            await Self.gradient(position)
                        }
                        return 30
                    }
                    for try await frames in group { #expect(frames == 30) }
                }
            }
        }
    }

    extension `Encoding Tests`.`Pool Tests` {
        @concurrent
        static func gradient(_ position: Ordinal) async -> Raster<Pixel.BGRA>? {
            `Encoding Tests`.gradient(position)
        }

        struct Armed: Clock.`Protocol`, Sendable {
            typealias Instant = Clock.Test.Instant

            let base = Clock.Test()
            let begun: AsyncStream<Void>
            let arm: AsyncStream<Void>.Continuation

            init() {
                (begun, arm) = AsyncStream.makeStream()
            }

            var now: Instant { base.now }

            func sleep(until deadline: Instant, tolerance: Swift.Duration?) async throws {
                arm.yield()
                try await base.sleep(until: deadline, tolerance: tolerance)
            }
        }
    }
#endif

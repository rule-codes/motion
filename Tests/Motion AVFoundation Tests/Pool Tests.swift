#if Encoding && canImport(AVFoundation)
    import AVFoundation
    import Clock_Concurrency
    import Dispatch
    import Thread_Executor
    import Foundation
    import Motion
    import Lock
    import Test_Apple
    import Testing

    @testable import Motion_AVFoundation

    extension `Encoding Tests` {
        /// AVFoundation's own readers stop when every thread of Swift's cooperative pool is busy (measured on macOS
        /// 27.2: a reader's next sample and a writer's receiver never answer then, a load and a writer fed through a
        /// pixel buffer adaptor do), so this package keeps the pool free of its blocking calls and its limits fire
        /// without a thread of the pool, on a machine of any size.
        @Suite(.deadline(.seconds(180))) struct `Pool Tests` {
            /// Blocks the calling thread until the semaphore is signalled.
            static func block(_ semaphore: DispatchSemaphore) {
                semaphore.wait()
            }

            /// How many of `count` signals came within `seconds`, all told.
            static func count(_ signals: DispatchSemaphore, _ count: Int, within seconds: Double) -> Int {
                let deadline = DispatchTime.now() + seconds
                var seen = 0
                while seen < count, signals.wait(timeout: deadline) == .success { seen += 1 }
                return seen
            }

            /// Waits for all `count` signals, however long they take, and gives `count`.
            static func all(_ signals: DispatchSemaphore, _ count: Int) -> Int {
                for _ in 0..<count { signals.wait() }
                return count
            }

            /// Runs `work` while as many tasks as the machine has active processors, one for each thread of the
            /// cooperative pool, block their threads; the caller waits on a reader's thread, outside the pool. Gives
            /// how many blocked, and whether `work` ended within `seconds`.
            static func busy(within seconds: Double, _ work: @escaping @Sendable () async -> Void) async -> (blocked: Int, ended: Bool) {
                let run = await busy(work, arriving: 10) { done in Self.count(done, 1, within: seconds) == 1 }
                return (run.blocked, run.outcome)
            }

            /// Runs `work` while every thread of the cooperative pool is blocked, as `busy(within:_:)` does, and
            /// meanwhile `waiting`, outside the pool, with the semaphore `work` signals when it ends. The pool fills
            /// within `arriving` seconds, or with nil once every thread is free, however long other tests hold them.
            /// Gives how many blocked, and what `waiting` gives.
            static func busy<Outcome: Sendable>(
                _ work: @escaping @Sendable () async -> Void,
                arriving seconds: Double? = nil,
                waiting: @escaping @Sendable (DispatchSemaphore) async -> Outcome
            ) async -> (blocked: Int, outcome: Outcome) {
                await withTaskExecutorPreference(Kernel.Thread.Executor()) {
                    let width = ProcessInfo.processInfo.activeProcessorCount
                    let (arrived, release, done) = (DispatchSemaphore(value: 0), DispatchSemaphore(value: 0), DispatchSemaphore(value: 0))
                    return await withDiscardingTaskGroup { group in
                        for _ in 0..<width {
                            group.addTask(executorPreference: globalConcurrentExecutor) {
                                arrived.signal()
                                Self.block(release)
                            }
                        }
                        let blocked = seconds.map { Self.count(arrived, width, within: $0) } ?? Self.all(arrived, width)
                        group.addTask(executorPreference: Kernel.Thread.Executor()) {
                            await work()
                            done.signal()
                        }
                        let outcome = await waiting(done)
                        for _ in 0..<width { release.signal() }
                        return (blocked, outcome)
                    }
                }
            }

            @Test func `a read whose samples cannot come while every thread of the pool is busy ends at its limit`() async throws {
                let movie = try await `Encoding Tests`.written(rate: .thirty)
                let failures = Failures()
                let clock = ContinuousClock()
                let start = clock.now
                let run = await Self.busy(within: 10) {
                    // swift-linter:disable:next do throws for typed catch
                    // REASON: TaskLocal.withValue throws untyped; the failure is checked by its case below.
                    do {
                        try await Motion.Encoding.Wait.$limit.withValue(.seconds(1)) {
                            _ = try await Motion.Encoding.read(movie.file) { _, _ in }
                        }
                    } catch {
                        failures.record(error)
                    }
                }
                let waited = clock.now - start
                #expect(run.blocked == ProcessInfo.processInfo.activeProcessorCount)
                #expect(run.ended)
                #expect(failures.all.count == 1)
                #expect(failures.all.allSatisfy { if case .unanswered = $0 as? Motion.Encoding.Error { true } else { false } }, "\(failures.all)")
                #expect(waited < .seconds(10))
            }

            @Test func `a limit fires on time while every thread of the pool is busy`() async {
                let held = DispatchSemaphore(value: 0)
                let failures = Failures()
                let clock = Armed()
                let run = await Self.busy {
                    // swift-linter:disable:next do throws for typed catch
                    // REASON: TaskLocal.withValue throws untyped; the failure is checked by its text below.
                    do {
                        try await Motion.Encoding.Wait.$clock.withValue(clock) {
                            try await Motion.Encoding.Wait.$limit.withValue(.milliseconds(200)) {
                                _ = try await Motion.Encoding.Wait.answer("a sample", on: Kernel.Thread.Executor()) {
                                    Self.block(held)
                                    return 7
                                }
                            }
                        }
                    } catch {
                        failures.record(error)
                    }
                } waiting: { done in
                    Self.block(clock.begun)
                    await clock.base.advance(by: .milliseconds(199))
                    let early = Self.count(done, 1, within: 0) == 1
                    await clock.base.advance(by: .milliseconds(1))
                    Self.block(done)
                    return early
                }
                held.signal()
                #expect(run.blocked == ProcessInfo.processInfo.activeProcessorCount)
                #expect(!run.outcome, "the limit fired before the clock reached it")
                #expect(failures.all.map { "\($0)" } == ["\(Motion.Encoding.Error.unanswered("a sample did not come within 0.2 seconds"))"])
            }

            @Test func `more reads at once than the machine has processors, beside a write, all end well within the limit`() async throws {
                let movie = try await `Encoding Tests`.written(rate: .thirty, frames: 30)
                let output = Scratch.url(".mp4")
                let reads = ProcessInfo.processInfo.activeProcessorCount + 2
                let clock = ContinuousClock()
                let start = clock.now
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
                #expect(clock.now - start < .seconds(10))
            }
        }
    }

    extension `Encoding Tests`.`Pool Tests` {
        @concurrent
        static func gradient(_ position: Ordinal) async -> Raster<Pixel.BGRA>? {
            `Encoding Tests`.gradient(position)
        }

        /// A test clock that signals `begun` when a sleep has begun, its deadline already taken from where the
        /// clock stands, so the test moves time only once the limit is armed.
        struct Armed: Clock.Nonsending, Sendable {
            typealias Instant = Clock.Test.Instant

            let base = Clock.Test()
            let begun = DispatchSemaphore(value: 0)

            var now: Instant { base.now }

            // swift-linter:disable:next untyped throws
            // REASON: `Clock.Nonsending.sleep(until:tolerance:)`, which this witnesses, throws untyped.
            func sleep(until deadline: Instant, tolerance: Swift.Duration?) async throws {
                begun.signal()
                try await base.sleep(until: deadline, tolerance: tolerance)
            }
        }

        /// The failures work recorded, from any thread.
        struct Failures: Sendable {
            struct State {
                var all: [any Swift.Error] = []
            }

            let state = Lock(State())

            func record(_ failure: any Swift.Error) {
                state.withLock { $0.all.append(failure) }
            }

            var all: [any Swift.Error] {
                state.withLock { $0.all }
            }
        }
    }
#endif

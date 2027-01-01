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
        @Suite(.hang, .deadline(.seconds(180))) struct `Wait Tests` {
            static func block(_ semaphore: DispatchSemaphore) {
                semaphore.wait()
            }

            static func signalled(_ semaphore: DispatchSemaphore) -> Bool {
                semaphore.wait(timeout: .now()) == .success
            }

            static func unanswered(_ failure: Motion.Encoding.Error) -> Bool {
                if case .unanswered = failure { return true }
                return false
            }

            @Test func `an answer within the limit is given, and the wait ends with it, not with the limit`() async throws {
                let answer = try await Motion.Encoding.Wait.$clock.withValue(Clock.Test()) {
                    try await Motion.Encoding.Wait.answer("seven", on: Thread::Thread.Executor()) { 7 }
                }
                #expect(answer == 7)
            }

            @Test func `a call that blocks its thread past the limit fails at the limit, naming what was waited for, and is left behind`() async throws {
                let held = DispatchSemaphore(value: 0)
                let stopped = DispatchSemaphore(value: 0)
                let clock = `Encoding Tests`.`Pool Tests`.Armed()
                let call = Task {
                    await #expect(throws: Motion.Encoding.Error.unanswered("a sample did not come within 0.15 seconds")) {
                        try await Motion.Encoding.Wait.$clock.withValue(clock) {
                            try await Motion.Encoding.Wait.$limit.withValue(.milliseconds(150)) {
                                try await Motion.Encoding.Wait.answer(
                                    "a sample",
                                    on: Thread::Thread.Executor(),
                                    stop: { stopped.signal() },
                                    {
                                        Self.block(held)
                                        return 7
                                    }
                                )
                            }
                        }
                    }
                }
                _ = await clock.begun.first { _ in true }
                await clock.base.advance(by: .milliseconds(149))
                #expect(!Self.signalled(stopped), "the limit fired before the clock reached it")
                await clock.base.advance(by: .milliseconds(1))
                _ = await call.value
                #expect(Self.signalled(stopped))
                held.signal()
            }

            @Test func `a limit of no time fails at once and starts nothing`() async {
                let started = DispatchSemaphore(value: 0)
                let executor = Thread::Thread.Executor()
                await #expect(throws: Motion.Encoding.Error.unanswered("a load did not come within 0.0 seconds")) {
                    try await Motion.Encoding.Wait.$limit.withValue(.zero) {
                        try await Motion.Encoding.Wait.answer("a load", on: executor) { started.signal() }
                    }
                }
                await Task(executorPreference: executor) {}.value
                #expect(!Self.signalled(started))
            }

            @Test func `every read, inspection, score, reduction and write fails with unanswered when its waits have no time`() async throws {
                let movie = try await `Encoding Tests`.written(rate: .thirty)
                let sound = try `Encoding Tests`.`Score Tests`.tone(seconds: 1)
                let output = { Scratch.url(".mp4") }
                await Motion.Encoding.Wait.$limit.withValue(.zero) {
                    do throws(Motion.Encoding.Error) {
                        _ = try await Motion.Encoding.Inspection(of: movie.file)
                        Issue.record("an inspection read without waiting")
                    } catch {
                        #expect(Self.unanswered(error), "\(error)")
                    }
                    do throws(Motion.Encoding.Error) {
                        _ = try await Motion.Encoding.read(movie.file) { _, _ in }
                        Issue.record("a read read without waiting")
                    } catch {
                        #expect(Self.unanswered(error), "\(error)")
                    }
                    do throws(Motion.Encoding.Error) {
                        _ = try await Motion.Decoding(movie.file)
                        Issue.record("a decoding read without waiting")
                    } catch {
                        #expect(Self.unanswered(error), "\(error)")
                    }
                    do throws(Motion.Encoding.Error) {
                        try await Motion.Encoding.score(movie.file, with: [Motion.Encoding.Cue(sound.file)], to: output().file)
                        Issue.record("a score was laid without waiting")
                    } catch {
                        #expect(Self.unanswered(error), "\(error)")
                    }
                    do throws(Motion.Encoding.Error) {
                        try await Motion.Encoding.reduced(movie.file, to: output().file, as: .height540)
                        Issue.record("a movie was reduced without waiting")
                    } catch {
                        #expect(Self.unanswered(error), "\(error)")
                    }
                    #if FileSystem
                        do throws(Motion.Encoding.Error) {
                            try await Motion.Encoding.reduced(movie.file, to: output().file, within: 1000)
                            Issue.record("a movie was reduced to a limit without waiting")
                        } catch {
                            #expect(Self.unanswered(error), "\(error)")
                        }
                    #endif
                    do throws(Motion.Encoding.Error) {
                        try await Motion.Encoding.mux(movie.file, sound.file, to: output().file)
                        Issue.record("a movie was joined without waiting")
                    } catch {
                        #expect(Self.unanswered(error), "\(error)")
                    }
                    do throws(Motion.Encoding.Error) {
                        try await Motion.Encoding(Motion.Format(width: 320, height: 180, rate: .thirty)).write(frames: 2, to: output().file) { `Encoding Tests`.gradient($0) }
                        Issue.record("a movie was written without waiting")
                    } catch {
                        #expect(Self.unanswered(error), "\(error)")
                    }
                }
            }

            @Test func `a decoding made in time fails with unanswered when its frames have no time`() async throws {
                let movie = try await Motion.Decoding((try await `Encoding Tests`.written(rate: .thirty)).file)
                await Motion.Encoding.Wait.$limit.withValue(.zero) {
                    do throws(Motion.Encoding.Error) {
                        _ = try await movie.frames(positions: [0])
                        Issue.record("a frame was decoded without waiting")
                    } catch {
                        #expect(Self.unanswered(error), "\(error)")
                    }
                }
                #expect(try await movie.frames(positions: [0]).count == 1)
            }
        }
    }
#endif

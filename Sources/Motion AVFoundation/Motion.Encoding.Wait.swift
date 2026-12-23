#if Encoding && canImport(AVFoundation)
    import AVFoundation
    import Clock_Concurrency
    import Thread
    import Motion

    extension Motion.Encoding {
        enum Wait {}
    }

    extension Motion.Encoding.Wait {
        @TaskLocal static var limit: Swift.Duration = .seconds(120)

        @TaskLocal static var clock: (any Clock.Nonsending<Swift.Duration>)? = nil

        static func answer<Answer: Sendable>(
            _ what: Swift.String,
            on executor: Thread::Thread.Executor,
            stop: (@Sendable () -> Void)? = nil,
            _ operation: @escaping @Sendable () async throws(Motion.Encoding.Error) -> Answer
        ) async throws(Motion.Encoding.Error) -> Answer {
            let limit = limit
            let answering: @concurrent @Sendable () async -> sending Result<Answer, Motion.Encoding.Error> = {
                do throws(Motion.Encoding.Error) {
                    return .success(try await operation())
                } catch {
                    return .failure(error)
                }
            }
            let answered =
                if let clock {
                    await Thread::Thread.Timeout.answer(within: limit, clock: clock, on: executor, expired: stop, answering)
                } else {
                    await Thread::Thread.Timeout.answer(within: limit, on: executor, expired: stop, answering)
                }
            guard let answered else { throw .unanswered("\(what) did not come within \(limit)") }
            return try answered.get()
        }

        static func load<Answer>(
            _ what: Swift.String,
            stop: @escaping @Sendable () -> Void,
            loading operation: () async throws(Motion.Encoding.Error) -> Answer
        ) async throws(Motion.Encoding.Error) -> Answer {
            let limit = limit
            let late = Motion.Encoding.Error.unanswered("\(what) did not come within \(limit)")
            guard limit > .zero else {
                stop()
                throw late
            }
            let timer = Thread::Thread.Timeout.Timer(after: limit, stop)
            do throws(Motion.Encoding.Error) {
                let answer = try await operation()
                guard timer.cancel() else { throw late }
                return answer
            } catch {
                guard timer.cancel() else { throw late }
                throw error
            }
        }

        static func sample(
            _ what: Swift.String,
            of samples: Held<Motion.Encoding.Samples>,
            failing failure: @escaping @Sendable (Swift.String) -> Motion.Encoding.Error,
            stop: (@Sendable () -> Void)? = nil
        ) async throws(Motion.Encoding.Error) -> CMReadySampleBuffer<CMSampleBuffer.DynamicContent>? {
            try await answer(what, on: samples.executor, stop: stop) { () async throws(Motion.Encoding.Error) in
                try await samples.next(failing: failure)
            }
        }

        static func export(_ what: Swift.String, of session: sending AVAssetExportSession, to url: URL) async throws(Motion.Encoding.Error) {
            let limit = limit
            let late = Motion.Encoding.Error.unanswered("\(what) did not move on within \(limit)")
            guard limit > .zero else { throw late }
            let states = session.states(updateInterval: 0.1)
            let (events, posting) = AsyncStream<Progress>.makeStream()
            let exporting = Task(executorPreference: Thread::Thread.Executor()) {
                do throws(Motion.Encoding.Error) {
                    try await Motion.Encoding.framework(failing: Motion.Encoding.Error.writer) { try await session.export(to: url, as: .mp4) }
                    posting.yield(.ended(.success(())))
                } catch {
                    posting.yield(.ended(.failure(error)))
                }
                posting.finish()
            }
            let watching = Task(executorPreference: Thread::Thread.Executor()) {
                var last: Swift.String?
                for await state in states {
                    let now =
                        switch state {
                        case .pending: "pending"
                        case .waiting: "waiting"
                        case .exporting(let progress): "\(progress.completedUnitCount) of \(progress.totalUnitCount)"
                        @unknown default: "\(state)"
                        }
                    guard now != last else { continue }
                    last = now
                    posting.yield(.moved)
                }
            }
            defer { watching.cancel() }
            while true {
                let event = await Thread::Thread.Timeout.answer(
                    within: limit,
                    expired: { exporting.cancel() },
                    {
                        var rest = events.makeAsyncIterator()
                        return await rest.next(isolation: nil)
                    }
                )
                switch event {
                case .some(.some(.ended(let result))): return try result.get()
                case .some(.some(.moved)): continue
                case .some(.none): throw Motion.Encoding.Error.writer("\(what) ended without saying how")
                case .none: throw late
                }
            }
        }
    }
#endif

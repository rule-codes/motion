#if Encoding && canImport(AVFoundation)
    import AVFoundation
    import Clock_Concurrency
    import Thread_Executor
    import Motion

    extension Motion.Encoding {
        /// The waits on AVFoundation: for a load, for a reader's next sample, for a writer to take one, for an
        /// export to move on. AVFoundation may never answer one: a reader's next sample blocks its thread until the
        /// file's bytes come and a decoder answers. So every wait has a limit, on the wall clock, kept by
        /// swift-executors' `Executor.Timeout`, and past it the work fails with `.unanswered`, naming what it waited
        /// for.
        enum Wait {}
    }

    extension Motion.Encoding.Wait {
        /// How long AVFoundation has to answer one wait. A load, a sample or an export's step takes milliseconds,
        /// and seconds on a machine whose every core is busy; one that has not come by now is not coming.
        @TaskLocal static var limit: Swift.Duration = .seconds(120)

        // swiftlint:disable no_any_protocol_existential
        /// The clock `answer` keeps its limit on. Nil, the default, is the wall clock, kept by `Executor.Timeout`'s
        /// dispatch timer; a test gives a clock it moves itself. Loads and exports keep the wall clock. It is an
        /// existential because a task-local holds one value, never a generic.
        @TaskLocal static var clock: (any Clock.Nonsending<Swift.Duration>)? = nil
        // swiftlint:enable no_any_protocol_existential

        /// What `operation` gives, or `.unanswered` with `what` once `limit` has passed on `clock` or the waiting
        /// task is cancelled.
        ///
        /// The operation runs as a task of its own on `executor`, a `Held` object's thread, so a call that blocks
        /// its thread blocks that one and the operation needs no thread of the pool. Past the limit the waiting
        /// caller goes on at once, `stop` is called, and the call that did not answer is left behind, not stopped:
        /// what it gives later is dropped. A limit of no time fails at once and starts nothing.
        static func answer<Answer: Sendable>(
            _ what: Swift.String,
            on executor: Kernel.Thread.Executor,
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
                    await Executor.Timeout.answer(within: limit, clock: clock, on: executor, expired: stop, answering)
                } else {
                    await Executor.Timeout.answer(within: limit, on: executor, expired: stop, answering)
                }
            guard let answered else { throw .unanswered("\(what) did not come within \(limit)") }
            return try answered.get()
        }

        /// What a load gives, or `.unanswered` with `what` once `limit` has passed on the wall clock.
        ///
        /// A load waits without holding a thread, and `stop`, an asset's `cancelLoading()`, ends it at once with a
        /// cancellation, so it runs in place and is ended rather than left behind; a limit of no time stops it
        /// before it starts.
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
            let timer = Executor.Timeout.Timer(after: limit, stop)
            do throws(Motion.Encoding.Error) {
                let answer = try await operation()
                guard timer.cancel() else { throw late }
                return answer
            } catch {
                guard timer.cancel() else { throw late }
                throw error
            }
        }

        /// The next sample of a reader's output, a failure of the reader's own failing with `failure`.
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

        /// An export to `url` as MP4. An export lasts as long as its movie needs, so what is waited for is the
        /// export moving on: once `limit` passes without a change in its state or progress, it is cancelled and
        /// fails with `.unanswered`; a failure of the export's own fails with `.writer`.
        static func export(_ what: Swift.String, of session: sending AVAssetExportSession, to url: URL) async throws(Motion.Encoding.Error) {
            let limit = limit
            let late = Motion.Encoding.Error.unanswered("\(what) did not move on within \(limit)")
            guard limit > .zero else { throw late }
            let states = session.states(updateInterval: 0.1)
            let (events, posting) = AsyncStream<Progress>.makeStream()
            let exporting = Task(executorPreference: Kernel.Thread.Executor()) {
                do throws(Motion.Encoding.Error) {
                    try await Motion.Encoding.framework(failing: Motion.Encoding.Error.writer) { try await session.export(to: url, as: .mp4) }
                    posting.yield(.ended(.success(())))
                } catch {
                    posting.yield(.ended(.failure(error)))
                }
                posting.finish()
            }
            let watching = Task(executorPreference: Kernel.Thread.Executor()) {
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
            let next = Progress.Next(events)
            while true {
                let event = await Executor.Timeout.answer(within: limit, expired: { exporting.cancel() }, { await next() })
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

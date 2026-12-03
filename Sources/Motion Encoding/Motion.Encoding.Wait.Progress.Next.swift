#if Encoding && canImport(AVFoundation)
    import Motion

    extension Motion.Encoding.Wait.Progress {
        /// The one reader of an export's events, so each wait for the next can be left behind by its limit.
        actor Next {
            var events: AsyncStream<Motion.Encoding.Wait.Progress>.Iterator

            init(_ events: AsyncStream<Motion.Encoding.Wait.Progress>) {
                self.events = events.makeAsyncIterator()
            }
        }
    }

    extension Motion.Encoding.Wait.Progress.Next {
        /// The next event, or nil once the export has said all it says.
        func callAsFunction() async -> Motion.Encoding.Wait.Progress? {
            var iterator = events
            let event = await iterator.next(isolation: self)
            // swift-linter:disable:next state split across await
            // REASON: one call at a time: `export` calls again only once the last call returned.
            events = iterator
            return event
        }
    }
#endif

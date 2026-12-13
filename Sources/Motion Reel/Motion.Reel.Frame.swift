#if Timeline
    public import Motion

    extension Motion.Reel {
        public struct Frame: Sendable, Hashable {
            public let position: Ordinal
            public let time: Rational

            public init(position: Ordinal, time: Rational) {
                self.position = position
                self.time = time
            }
        }
    }
#endif

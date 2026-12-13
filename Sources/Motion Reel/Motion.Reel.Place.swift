#if Timeline
    public import Motion

    extension Motion.Reel {
        public struct Place: Sendable, Hashable {
            public let part: Ordinal
            public let key: Key
            public let frame: Ordinal

            public init(part: Ordinal, key: Key, frame: Ordinal) {
                self.part = part
                self.key = key
                self.frame = frame
            }
        }
    }
#endif

#if Formatter
    public import Motion

    extension Motion.Preview.Film {
        public struct Mark: Hashable, Sendable {
            public let name: String
            public let first: Ordinal

            public init(_ name: String, at first: Ordinal) {
                self.name = name
                self.first = first
            }
        }
    }
#endif

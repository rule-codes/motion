#if Formatter
    public import Motion

    extension Motion.Preview.Film {
        public struct Cell: Hashable, Sendable {
            public let mark: Mark
            public let x: Double
            public let width: Double

            public init(mark: Mark, x: Double, width: Double) {
                self.mark = mark
                self.x = x
                self.width = width
            }
        }
    }
#endif

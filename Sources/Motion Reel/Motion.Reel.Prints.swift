#if Timeline
    public import Byte
    public import Motion

    extension Motion.Reel {
        public struct Prints: Sendable, Equatable {
            public let sheets: [String: [Byte]]
            public let stills: [Ordinal: [Byte]]
            public let pictures: [String: [Byte]]

            public init(sheets: [String: [Byte]], stills: [Ordinal: [Byte]], pictures: [String: [Byte]] = [:]) {
                self.sheets = sheets
                self.stills = stills
                self.pictures = pictures
            }
        }
    }

    extension Motion.Reel.Prints: Swift.Hashable where Key: Swift.Hashable {}
#endif

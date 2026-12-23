#if Timeline
    public import Motion
    public import Picture

    extension Motion.Reel {
        public struct Proof: Sendable, Equatable {
            public let sheets: [Sheet]
            public let stills: [Ordinal]
            public let pictures: [String: Picture::Picture]

            public init(sheets: [Sheet] = [], stills: [Ordinal] = [], pictures: [String: Picture::Picture] = [:]) {
                self.sheets = sheets
                self.stills = stills
                self.pictures = pictures
            }
        }
    }

    extension Motion.Reel.Proof {
        public static func overview(of frames: Cardinal) -> Self {
            overview(of: (0..<Int(clamping: frames)).map { Ordinal(UInt($0)) })
        }

        public static func overview(of frames: [Ordinal]) -> Self {
            let count = frames.count
            guard count > 0 else { return Self() }
            let step = (count + 59) / 60
            let shown = stride(from: 0, to: count, by: step).map { frames[$0] }
            let stills = Array(Set([0, count / 2, count - 1])).sorted().map { frames[$0] }
            return Self(sheets: [Motion.Reel.Sheet(frames: shown, columns: 10)], stills: stills)
        }
    }

    extension Motion.Reel.Proof: Swift.Hashable where Key: Swift.Hashable {}
#endif

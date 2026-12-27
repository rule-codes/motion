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
            overview(of: (0..<UInt(clamping: Int(clamping: frames))).map { Ordinal($0) })
        }

        public static func overview(of frames: [Ordinal]) -> Self {
            let count = frames.count
            guard count > 0 else { return Self() }
            let step = (count - 1) / 60 &+ 1
            let kept = [0, count / 2, count - 1]
            let shown = frames.enumerated().compactMap { $0.offset.isMultiple(of: step) ? $0.element : nil }
            let stills = frames.enumerated().compactMap { kept.contains($0.offset) ? $0.element : nil }
            return Self(sheets: [Motion.Reel.Sheet(frames: shown, columns: 10)], stills: stills)
        }
    }

    extension Motion.Reel.Proof: Swift.Hashable where Key: Swift.Hashable {}
#endif

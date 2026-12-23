#if Timeline
    public import Motion
    public import Picture

    extension Motion.Reel {
        public struct Sheet: Sendable, Equatable {
            public let name: String
            public let frames: [Ordinal]
            public let columns: Cardinal
            public let gap: Cardinal
            public let fill: Picture::Picture.Color

            public init(
                _ name: String = "",
                frames: [Ordinal],
                columns: Cardinal,
                gap: Cardinal = 12,
                fill: Picture::Picture.Color = Picture::Picture.Color(gray: 0.12)
            ) {
                self.name = name
                self.frames = frames
                self.columns = columns
                self.gap = gap
                self.fill = fill
            }
        }
    }

    extension Motion.Reel.Sheet: Swift.Hashable where Key: Swift.Hashable {}
#endif

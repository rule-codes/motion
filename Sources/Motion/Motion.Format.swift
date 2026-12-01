public import Cardinal

extension Motion {
    /// What a film is drawn and written at: its raster's width and height in pixels, and how many frames a second.
    public struct Format: Sendable, Hashable {
        public var width: Cardinal
        public var height: Cardinal
        public var rate: Rate

        public init(width: Cardinal, height: Cardinal, rate: Rate = .thirty) {
            self.width = width
            self.height = height
            self.rate = rate
        }
    }
}

extension Motion.Format {
    /// 1920 × 1080 at thirty frames a second.
    public static let wide = Self(width: 1920, height: 1080)

    /// 1080 × 1350 at thirty frames a second.
    public static let portrait = Self(width: 1080, height: 1350)

    /// 1080 × 1920 at thirty frames a second.
    public static let tall = Self(width: 1080, height: 1920)
}

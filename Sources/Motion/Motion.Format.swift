public import Cardinal

extension Motion {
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
    public static let wide = Self(width: 1920, height: 1080)

    public static let portrait = Self(width: 1080, height: 1350)

    public static let tall = Self(width: 1080, height: 1920)
}

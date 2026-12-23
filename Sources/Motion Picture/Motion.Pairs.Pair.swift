#if Picture
    public import Motion
    public import Pixel

    extension Motion.Pairs {
        public struct Pair: Sendable, Equatable {
            public var time: Rational

            public var reference: Raster<Pixel::Pixel.BGRA>?

            public var other: Raster<Pixel::Pixel.BGRA>?

            public init(time: Rational, reference: Raster<Pixel::Pixel.BGRA>?, other: Raster<Pixel::Pixel.BGRA>?) {
                self.time = time
                self.reference = reference
                self.other = other
            }
        }
    }

    extension Motion.Pairs.Pair: Swift.Hashable {}
#endif

#if Picture
    public import Motion
    public import Pixel

    extension Motion.Pairs {
        /// The frames two films show at one instant: the reference's and the other's, each nil where the film
        /// shows nothing then.
        public struct Pair: Sendable, Equatable {
            /// The instant, in seconds from each film's start.
            public var time: Rational

            /// The reference film's frame, set on the left.
            public var reference: Raster<Pixel::Pixel.BGRA>?

            /// The other film's frame, set on the right.
            public var other: Raster<Pixel::Pixel.BGRA>?

            public init(time: Rational, reference: Raster<Pixel::Pixel.BGRA>?, other: Raster<Pixel::Pixel.BGRA>?) {
                self.time = time
                self.reference = reference
                self.other = other
            }
        }
    }
#endif

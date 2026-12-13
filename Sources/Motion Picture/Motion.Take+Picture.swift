#if Picture
    public import Matrix
    public import Motion
    public import Picture

    extension Picture {
        public init(
            _ take: Motion.Take,
            at instant: Rational,
            outside: Motion.Take.Edge = .empty,
            placement: Picture.Transform = .identity,
            sampling: Raster<Picture.Pixel>.Sampling = .bilinear,
            edge: Raster<Picture.Pixel>.Edge = .constant(.transparent)
        ) {
            self.init(take, at: instant, outside: outside, placement: Matrix<3, 3, Double>(placement), sampling: sampling, edge: edge)
        }

        public init(
            _ take: Motion.Take,
            at instant: Rational,
            outside: Motion.Take.Edge = .empty,
            placement: Matrix<3, 3, Double>,
            sampling: Raster<Picture.Pixel>.Sampling = .bilinear,
            edge: Raster<Picture.Pixel>.Edge = .constant(.transparent)
        ) {
            guard let frame = take.frame(at: instant, outside: outside) else {
                self = .empty
                return
            }
            self.init(frame, placement: placement, sampling: sampling, edge: edge)
        }
    }
#endif

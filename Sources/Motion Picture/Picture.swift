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

#if Picture
    public import Matrix
    public import Motion
    public import Picture
    import Vector

    extension Picture {
        public init(
            _ frame: Motion.Take.Frame,
            placement: Matrix<3, 3, Double>,
            sampling: Raster<Picture.Pixel>.Sampling = .bilinear,
            edge: Raster<Picture.Pixel>.Edge = .constant(.transparent)
        ) {
            let (width, height) = (Double(Int(clamping: frame.width)), Double(Int(clamping: frame.height)))
            func corner(_ x: Double, _ y: Double) -> Picture.Plane.Point<2>? {
                placement.projected(Vector([x, y])).map { Picture.Plane.Point<2>([$0[0], $0[1]]) }
            }
            guard let first = corner(0, 0), let second = corner(width, 0), let third = corner(width, height), let fourth = corner(0, height)
            else {
                self = .empty
                return
            }
            let area = Picture.Plane.Path.polygon(vertices: [first, second, third, fourth]) ?? Picture.Plane.Path(subpaths: [])
            self = [.fill(area, .image(Picture.Image(frame, placement: placement, sampling: sampling, edge: edge)))]
        }

        public init(
            _ frame: Motion.Take.Frame,
            placement: Picture.Transform = .identity,
            sampling: Raster<Picture.Pixel>.Sampling = .bilinear,
            edge: Raster<Picture.Pixel>.Edge = .constant(.transparent)
        ) {
            self.init(frame, placement: Matrix<3, 3, Double>(placement), sampling: sampling, edge: edge)
        }
    }
#endif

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
            let corners = [(0, 0), (width, 0), (width, height), (0, height)].map { x, y in
                let point = placement.projected(Vector([x, y]))
                return Picture.Plane.Point<2>([point[0], point[1]])
            }
            let area = Picture.Plane.Path.polygon(vertices: corners) ?? Picture.Plane.Path(subpaths: [])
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

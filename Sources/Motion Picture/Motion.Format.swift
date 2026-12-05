#if Picture
    public import Motion
    public import Picture

    extension Motion.Format {
        /// The raster's size as lengths on the picture plane.
        public var size: Picture.Plane.Size<2> {
            Picture.Plane.Size<2>([Double(Int(clamping: width)), Double(Int(clamping: height))])
        }

        /// The raster's middle.
        public var middle: Picture.Plane.Point<2> { point(at: Scale([0.5, 0.5])) }

        /// The whole raster as a rectangle of the picture plane.
        public var frame: Picture.Plane.Rectangle {
            Picture.Plane.Rectangle(llx: 0, lly: 0, urx: .quantized(size.width.underlying), ury: .quantized(size.height.underlying))
        }

        /// The point `rise` above the middle of the raster's bottom edge, where a caption or a name stands.
        public func foot(_ rise: Double) -> Picture.Plane.Point<2> {
            Picture.Plane.Point<2>([size.width.underlying / 2, size.height.underlying - rise])
        }

        /// A point of the raster at fractions of its width and height, from the top left, unclamped.
        public func point(at fractions: Scale<2, Double>) -> Picture.Plane.Point<2> {
            frame.point(at: fractions)
        }
    }
#endif

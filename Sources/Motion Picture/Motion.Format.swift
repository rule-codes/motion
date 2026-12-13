#if Picture
    public import Motion
    public import Picture

    extension Motion.Format {
        public var size: Picture.Plane.Size<2> {
            Picture.Plane.Size<2>([Double(Int(clamping: width)), Double(Int(clamping: height))])
        }

        public var middle: Picture.Plane.Point<2> { point(at: Scale([0.5, 0.5])) }

        public var frame: Picture.Plane.Rectangle {
            Picture.Plane.Rectangle(llx: 0, lly: 0, urx: .quantized(size.width.underlying), ury: .quantized(size.height.underlying))
        }

        public func foot(_ rise: Double) -> Picture.Plane.Point<2> {
            Picture.Plane.Point<2>([size.width.underlying / 2, size.height.underlying - rise])
        }

        public func point(at fractions: Scale<2, Double>) -> Picture.Plane.Point<2> {
            frame.point(at: fractions)
        }
    }
#endif

#if Picture
    import Motion
    import Motion_Picture
    import Picture
    import Testing

    @Suite struct `Format Tests` {
        @Test func `the foot is the middle of the bottom edge, raised by the rise, from the top left`() {
            #expect(Motion.Format.wide.foot(40) == Picture.Plane.Point<2>([960, 1040]))
            #expect(Motion.Format.portrait.foot(0) == Picture.Plane.Point<2>([540, 1350]))
            #expect(Motion.Format.wide.foot(540) == Motion.Format.wide.middle)
        }

        @Test func `a point is at fractions of the raster's size, from the top left`() {
            #expect(Motion.Format.wide.size == Picture.Plane.Size<2>([1920, 1080]))
            #expect(Motion.Format.wide.point(at: Scale([0.5, 0.25])) == Picture.Plane.Point<2>([960, 270]))
            #expect(Motion.Format.portrait.point(at: Scale([1, 1])) == Picture.Plane.Point<2>([1080, 1350]))
        }
    }
#endif

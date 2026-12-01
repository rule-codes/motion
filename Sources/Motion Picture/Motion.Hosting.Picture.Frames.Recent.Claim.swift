#if Picture
    import Motion
    import Picture
    import Picture_Drawing

    extension Motion.Hosting.Picture.Frames.Recent {
        enum Claim: Sendable {
            /// The picture is this frame's to draw.
            case owner
            /// The picture is being drawn, and the frame is left with the one drawing it.
            case left
            /// The picture's drawing.
            case drawn(Picture::Picture.Drawing.Pixels)
        }
    }
#endif

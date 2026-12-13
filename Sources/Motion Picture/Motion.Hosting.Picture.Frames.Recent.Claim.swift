#if Picture
    import Motion
    import Picture
    import Picture_Drawing

    extension Motion.Hosting.Picture.Frames.Recent {
        enum Claim: Sendable {
            case owner
            case left
            case drawn(Picture::Picture.Drawing.Pixels)
        }
    }
#endif

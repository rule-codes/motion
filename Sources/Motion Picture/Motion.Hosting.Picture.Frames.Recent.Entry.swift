#if Picture
    import Motion
    import Picture
    import Picture_Drawing

    extension Motion.Hosting.Picture.Frames.Recent {
        enum Entry: Sendable {
            case drawing(run: Int, [Waiting])
            case drawn(Picture::Picture.Drawing.Pixels)
        }
    }
#endif

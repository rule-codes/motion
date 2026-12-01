#if Picture
    import Motion
    import Picture
    import Picture_Drawing

    extension Motion.Hosting.Picture.Frames.Recent {
        enum Entry: Sendable {
            /// Being drawn by a frame of this run, with the frames of the run left with it.
            case drawing(run: Int, [Waiting])
            case drawn(Picture::Picture.Drawing.Pixels)
        }
    }
#endif

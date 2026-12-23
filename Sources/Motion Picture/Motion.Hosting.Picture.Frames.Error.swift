#if Picture
    public import Motion
    public import Picture

    extension Motion.Hosting.Picture.Frames {
        public enum Error: Swift.Error, Sendable, Equatable {
            case renderer(Picture::Picture.Renderer.Error, at: Ordinal)

            case building(Typesetting.Error, at: Ordinal)

            case sheet(Raster<Picture::Picture.Pixel>.Error)
        }
    }

    extension Motion.Hosting.Picture.Frames.Error: Swift.Hashable {}
#endif

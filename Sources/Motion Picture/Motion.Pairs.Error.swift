#if Picture
    public import Motion
    public import Picture
    public import Picture_PNG

    extension Motion.Pairs {
        public enum Error: Swift.Error, Sendable {
            case sheet(Raster<Picture::Picture.Pixel>.Error)

            case label(Typesetting.Error)

            case renderer(Picture::Picture.Renderer.Error)

            case png(W3C.PNG.Image.Error)
        }
    }

    extension Motion.Pairs.Error: Swift.Equatable {}
    extension Motion.Pairs.Error: Swift.Hashable {}
#endif

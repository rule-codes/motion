#if Picture
    public import Motion
    public import Picture
    import Picture_CPU
    public import Pixel
    import Dependency

    extension Motion.Hosting {
        public enum Picture {}
    }

    extension Motion.Hosting.Picture {
        public static func raster(
            _ picture: Picture::Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture::Picture.Color = .black
        ) throws(Picture::Picture.Renderer.Error) -> Raster<Pixel::Pixel.BGRA> {
            var drawn = Raster<Picture::Picture.Pixel>(width: width, height: height, repeating: background.pixel)
            try Dependency.Scope[Picture::Picture.Renderer.self].render(picture, into: &drawn)
            return drawn.map { pixel in Pixel::Pixel.BGRA(pixel) }
        }
    }
#endif

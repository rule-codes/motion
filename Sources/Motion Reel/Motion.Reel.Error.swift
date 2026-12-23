#if Timeline
    public import Motion
    public import Motion_Picture
    public import Picture
    public import Picture_PNG

    extension Motion.Reel {
        public enum Error: Swift.Error, Sendable, Equatable {
            case building(Key, Typesetting.Error)

            case outside(Ordinal)

            case frames(Motion.Hosting.Picture.Frames.Error)

            case sheet(Raster<Picture::Picture.Pixel>.Error)

            case png(W3C.PNG.Image.Error)

            case take(Motion.Take.Error)
        }
    }

    extension Motion.Reel.Error: Swift.Hashable where Key: Swift.Hashable {}
#endif

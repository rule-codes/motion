#if Picture
    public import Motion
    public import Picture

    extension Motion.Hosting.Picture.Frames {
        /// Why frames were not drawn.
        public enum Error: Swift.Error, Sendable, Equatable {
            /// The renderer failed at the frame at a position, with its error as it came: an image's drawing that
            /// failed for a reason of its own, such as a take's damaged frame, is `.drawing` of that reason.
            case renderer(Picture::Picture.Renderer.Error, at: Ordinal)

            /// The picture of the frame at a position could not be built: its words did not set.
            case building(Typesetting.Error, at: Ordinal)

            /// The frames could not be laid out as a sheet.
            case sheet(Raster<Picture::Picture.Pixel>.Error)
        }
    }
#endif

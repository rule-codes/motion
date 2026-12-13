#if Picture
    public import Motion
    public import Picture

    extension Motion.Take.Frame: Picture::Picture.Image.Drawing {
        public func raster(through renderer: Picture::Picture.Renderer) throws(Picture::Picture.Renderer.Error) -> Raster<Picture::Picture.Pixel> {
            do throws(Motion.Take.Error) {
                return Raster<Picture::Picture.Pixel>(try raster())
            } catch {
                throw .drawing(.init(error))
            }
        }
    }
#endif

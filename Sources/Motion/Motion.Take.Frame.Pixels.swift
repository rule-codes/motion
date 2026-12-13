public import Byte
import Pixel
import Raster

extension Motion.Take.Frame {
    enum Pixels: Sendable {
        case held(Raster<Pixel.BGRA>)
        case read(@Sendable () throws(Motion.Take.Error) -> Raster<Pixel.BGRA>)
        case compressed([Byte])
    }
}

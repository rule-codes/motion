#if Encoding && canImport(AVFoundation)
    public import CoreVideo
    public import Motion

    extension Motion.Encoding {
        /// A frame handed to the writer: encoded pixels, which it copies into a pixel buffer of its own, or a pixel
        /// buffer already holding the frame, such as one the GPU drew into, which it takes as it is.
        public enum Frame: Sendable {
            case raster(Raster<Pixel.BGRA>)
            case buffer(CVReadOnlyPixelBuffer)
        }

        /// A pixel buffer of 8-bit BGRA, as the writer takes it, whose memory is an IOSurface a Metal texture can
        /// be made over, for drawing a frame on the GPU without the CPU copying it; nil where one cannot be made.
        public static func buffer(width: Cardinal, height: Cardinal) -> CVReadOnlyPixelBuffer? {
            var attributes = CVPixelBufferCreationAttributes(
                pixelFormatType: CVPixelFormatType(rawValue: kCVPixelFormatType_32BGRA),
                size: CVImageSize(width: Int(clamping: width), height: Int(clamping: height)),
                compatibility: [.cgBitmapContext, .cgImage, .metalTexture]
            )
            attributes.backing = .ioSurface
            // swift-linter:disable:next do throws for typed catch
            // REASON: CVMutablePixelBuffer.init throws untyped CoreVideo errors; failure falls back to CPU raster.
            do {
                return CVReadOnlyPixelBuffer(try CVMutablePixelBuffer(attributes))
            } catch {
                return nil
            }
        }
    }
#endif

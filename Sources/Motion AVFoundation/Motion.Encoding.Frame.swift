#if Encoding && canImport(AVFoundation)
    public import AVFoundation
    public import Motion

    extension Motion.Encoding {
        public enum Frame: Sendable {
            case raster(Raster<Pixel.BGRA>)
            case buffer(CVReadOnlyPixelBuffer)
        }

        public static func buffer(width: Cardinal, height: Cardinal) -> Frame? {
            var attributes = CVPixelBufferCreationAttributes(
                pixelFormatType: CVPixelFormatType(rawValue: kCVPixelFormatType_32BGRA),
                size: CVImageSize(width: Int(clamping: width), height: Int(clamping: height)),
                compatibility: [.cgBitmapContext, .cgImage, .metalTexture]
            )
            attributes.backing = .ioSurface
            // swift-linter:disable:next do throws for typed catch
            // REASON: CVMutablePixelBuffer.init throws untyped CoreVideo errors; failure falls back to CPU raster.
            do {
                return .buffer(CVReadOnlyPixelBuffer(try CVMutablePixelBuffer(attributes)))
            } catch {
                return nil
            }
        }
    }

    extension Motion.Encoding.Frame {
        public func raster(width: Cardinal, height: Cardinal) -> Raster<Pixel.BGRA>? {
            switch self {
            case .raster(let raster):
                return raster.width == width && raster.height == height ? raster : nil

            case .buffer(let buffer):
                guard let width = Int(exactly: width), let height = Int(exactly: height) else { return nil }
                return Self.raster(of: buffer, width: width, height: height)
            }
        }

        public func surface<Result>(_ body: (IOSurfaceRef) -> Result) -> Result? {
            guard case .buffer(let buffer) = self else { return nil }
            var result: Result?
            buffer.withUnsafeBackingIOSurfaceIfPresent { surface in
                result = body(surface)
            }
            return result
        }

        static func raster(of buffer: CVReadOnlyPixelBuffer, width: Int, height: Int) -> Raster<Pixel.BGRA>? {
            buffer.withUnsafeBuffer { (pixels: CVPixelBuffer) -> Raster<Pixel.BGRA>? in
                guard CVPixelBufferGetWidth(pixels) == width, CVPixelBufferGetHeight(pixels) == height,
                    CVPixelBufferLockBaseAddress(pixels, .readOnly) == kCVReturnSuccess
                else { return nil }
                defer { CVPixelBufferUnlockBaseAddress(pixels, .readOnly) }
                guard let base = unsafe CVPixelBufferGetBaseAddress(pixels) else { return nil }
                let stride = CVPixelBufferGetBytesPerRow(pixels)
                let row = width * 4
                let source = unsafe UnsafeRawBufferPointer(start: base, count: stride * height)
                var bytes = [UInt8](repeating: 0, count: row * height)
                bytes.withUnsafeMutableBytes { target in
                    for line in (0..<height) {
                        let from = line * stride
                        unsafe UnsafeMutableRawBufferPointer(rebasing: target[(line * row)..<((line + 1) * row)])
                            .copyMemory(from: UnsafeRawBufferPointer(rebasing: source[from..<(from + row)]))
                    }
                }
                do throws(Pixel.BGRA.Error) {
                    return try Raster(width: Cardinal(UInt(width)), height: Cardinal(UInt(height)), bytes: bytes.span.bytes)
                } catch {
                    return nil
                }
            }
        }
    }
#endif

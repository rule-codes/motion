#if Picture
    public import Motion
    public import Picture
    public import Picture_Coder
    import Pixel

    extension Motion.Take.Frame: Picture::Picture.Coder.Drawing {
        public static var kind: Swift.String { "Motion.Take.Frame" }

        public func write(into writer: inout Picture::Picture.Coder.Writer) throws(Picture::Picture.Coder.Error) {
            let raster: Raster<Pixel::Pixel.BGRA>
            do throws(Motion.Take.Error) {
                raster = try self.raster()
            } catch {
                throw .unwritable("Motion.Take.Frame, whose pixels could not be read")
            }
            writer.number(UInt64(clamping: UInt(width)))
            writer.number(UInt64(clamping: UInt(height)))
            for pixel in raster.pixels {
                writer.tag(pixel.blue)
                writer.tag(pixel.green)
                writer.tag(pixel.red)
                writer.tag(pixel.alpha)
            }
        }

        public init(from reader: inout Picture::Picture.Coder.Reader) throws(Picture::Picture.Coder.Error) {
            let (columns, rows) = (try reader.number(), try reader.number())
            guard let width = UInt(exactly: columns), let height = UInt(exactly: rows),
                case (let count, false) = width.multipliedReportingOverflow(by: height), count <= reader.bytes.count.magnitude / 4
            else { throw .ended }
            let length = Swift.max(Int(clamping: count &* 4), 0)
            let bytes = reader.bytes.prefix(length).map { UInt8(bitPattern: $0) }
            reader.bytes = reader.bytes.dropFirst(length)
            do throws(Pixel::Pixel.BGRA.Error) {
                self.init(try Raster(width: Cardinal(width), height: Cardinal(height), bytes: bytes.span.bytes))
            } catch {
                throw .invalid("Motion.Take.Frame pixels")
            }
        }
    }
#endif

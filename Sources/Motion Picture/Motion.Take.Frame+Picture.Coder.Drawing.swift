#if Picture
    public import Motion
    public import Picture
    public import Picture_Coder
    import Pixel

    extension Motion.Take.Frame: Picture::Picture.Coder.Drawing {
        public static var kind: Swift.String { "Motion.Take.Frame" }

        /// The frame's width and height, eight bytes each, and its encoded pixels, four bytes each in their own
        /// order: blue, green, red, alpha. A frame whose pixels cannot be read cannot be written.
        public func write(into writer: inout Picture::Picture.Coder.Writer) throws(Picture::Picture.Coder.Error) {
            let raster: Raster<Pixel::Pixel.BGRA>
            do throws(Motion.Take.Error) {
                raster = try self.raster()
            } catch {
                throw .unwritable("Motion.Take.Frame, whose pixels could not be read")
            }
            writer.number(UInt64(Int(clamping: width)))
            writer.number(UInt64(Int(clamping: height)))
            for pixel in raster.pixels {
                writer.tag(pixel.blue)
                writer.tag(pixel.green)
                writer.tag(pixel.red)
                writer.tag(pixel.alpha)
            }
        }

        public init(from reader: inout Picture::Picture.Coder.Reader) throws(Picture::Picture.Coder.Error) {
            let (columns, rows) = (try reader.number(), try reader.number())
            guard let width = UInt(exactly: columns), let height = UInt(exactly: rows) else { throw .invalid("Motion.Take.Frame size") }
            let (count, overflow) = width.multipliedReportingOverflow(by: height)
            guard !overflow, count <= UInt(reader.bytes.count / 4) else { throw .ended }
            let length = Int(count) * 4
            let bytes = reader.bytes.prefix(length).map { UInt8(bitPattern: $0) }
            reader.bytes.removeFirst(length)
            do throws(Pixel::Pixel.BGRA.Error) {
                self.init(try Raster(width: Cardinal(width), height: Cardinal(height), bytes: bytes.span.bytes))
            } catch {
                throw .invalid("Motion.Take.Frame pixels")
            }
        }
    }
#endif

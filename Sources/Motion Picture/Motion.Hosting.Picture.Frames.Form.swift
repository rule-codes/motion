#if Picture
    public import Byte
    import Binary
    public import Motion
    public import Picture
    public import Picture_PNG
    public import Pixel
    import IETF_RFC_1951

    extension Motion.Hosting.Picture.Frames {
        public struct Form<Frame: Sendable>: Sendable {
            public let name: (@Sendable (_ position: Ordinal) -> Swift.String)?
            public let make: @Sendable (_ position: Ordinal, _ raster: Raster<Picture::Picture.Pixel>) -> Frame
            public let bytes: @Sendable (Frame) -> [Byte]?
            public let frame: @Sendable ([Byte]) -> Frame?

            public let encoded: (@Sendable (_ position: Ordinal, _ raster: Raster<Pixel::Pixel.BGRA>) -> Frame)?

            public init(
                name: (@Sendable (_ position: Ordinal) -> Swift.String)?,
                make: @escaping @Sendable (_ position: Ordinal, _ raster: Raster<Picture::Picture.Pixel>) -> Frame,
                encoded: (@Sendable (_ position: Ordinal, _ raster: Raster<Pixel::Pixel.BGRA>) -> Frame)? = nil,
                bytes: @escaping @Sendable (Frame) -> [Byte]?,
                frame: @escaping @Sendable ([Byte]) -> Frame?
            ) {
                self.name = name
                self.make = make
                self.encoded = encoded
                self.bytes = bytes
                self.frame = frame
            }

            public init(_ make: @escaping @Sendable (_ position: Ordinal, _ raster: Raster<Picture::Picture.Pixel>) -> Frame) {
                self.init(name: nil, make: make, bytes: { _ in nil }, frame: { _ in nil })
            }
        }
    }

    extension Motion.Hosting.Picture.Frames.Form where Frame == Raster<Pixel::Pixel.BGRA> {
        public static var movie: Self {
            Self(
                name: { _ in "Picture::Picture.Encoded.Pixel" },
                make: { _, raster in raster.map { pixel in Pixel::Pixel.BGRA(pixel) } },
                encoded: { _, raster in raster },
                bytes: { raster in Motion.Hosting.Picture.Frames.kept(raster) },
                frame: { bytes in Motion.Hosting.Picture.Frames.movie(bytes) }
            )
        }

        public static var deflated: Self {
            Self(
                name: { _ in "Picture::Picture.Encoded.Pixel deflate fast" },
                make: { _, raster in raster.map { pixel in Pixel::Pixel.BGRA(pixel) } },
                encoded: { _, raster in raster },
                bytes: { raster in IETF.RFC.`1951`.compress(Motion.Hosting.Picture.Frames.kept(raster), level: .fast) },
                frame: { bytes in
                    do throws(IETF.RFC.`1951`.Error) {
                        let inflated = try IETF.RFC.`1951`.decompress(bytes)
                        return Motion.Hosting.Picture.Frames.movie(inflated)
                    } catch {
                        return nil
                    }
                }
            )
        }
    }

    extension Motion.Hosting.Picture.Frames.Form where Frame == Raster<Pixel::Pixel.BGRA> {
        public static var buffer: Self {
            let deflated = Self.deflated
            return Self(
                name: { _ in "Picture::Picture.Encoded.Pixel deflate fast, from a pixel buffer" },
                make: deflated.make,
                encoded: deflated.encoded,
                bytes: deflated.bytes,
                frame: deflated.frame
            )
        }
    }

    extension Motion.Hosting.Picture.Frames.Form where Frame == Motion.Take.Frame {
        public static var take: Self {
            Self(
                name: { _ in "Motion.Take.Frame deflate fast" },
                make: { _, raster in Motion.Take.Frame(compressing: raster.map { pixel in Pixel::Pixel.BGRA(pixel) }) },
                encoded: { _, raster in Motion.Take.Frame(compressing: raster) },
                bytes: { frame in frame.compressed.map { Motion.Hosting.Picture.Frames.kept(frame.width, frame.height) + $0 } },
                frame: { bytes in Motion.Hosting.Picture.Frames.take(bytes) }
            )
        }
    }

    extension Motion.Hosting.Picture.Frames.Form where Frame == Raster<Picture::Picture.Pixel> {
        public static func working(
            _ name: Swift.String,
            _ transform: @escaping @Sendable (Raster<Picture::Picture.Pixel>) -> Raster<Picture::Picture.Pixel>
        ) -> Self {
            Self(
                name: { _ in name },
                make: { _, raster in transform(raster) },
                bytes: { raster in Motion.Hosting.Picture.Frames.working(raster) },
                frame: { bytes in Motion.Hosting.Picture.Frames.working(bytes, from: 0)?.raster }
            )
        }
    }

    extension Motion.Hosting.Picture.Frames.Form where Frame == Result<[Byte], W3C.PNG.Image.Error> {
        public static var png: Self {
            Self(
                name: { _ in "PNG up fast" },
                make: { _, raster in Result { () throws(W3C.PNG.Image.Error) in try Motion.Hosting.Picture.Frames.png(raster) } },
                bytes: { made in if case .success(let bytes) = made { bytes } else { nil } },
                frame: { bytes in .success(bytes) }
            )
        }
    }

    extension Motion.Hosting.Picture.Frames {
        public static func png(_ raster: Raster<Picture::Picture.Pixel>) throws(W3C.PNG.Image.Error) -> [Byte] {
            W3C.PNG.serialize(try W3C.PNG.Image(raster), filter: .fixed(.up), level: .fast)
        }

        public static func number(_ bytes: [Byte], at offset: Ordinal) -> UInt64 {
            guard let offset = Int(exactly: offset) else { return .max }
            return UInt64(bytes: bytes.dropFirst(Swift.max(offset, 0)).prefix(8), endianness: .little) ?? .max
        }

        static func kept<Pixel>(_ raster: Raster<Pixel>) -> [Byte] {
            raster.pixels.withUnsafeBytes { memory in
                var bytes: [Byte] = []
                bytes.reserveCapacity(memory.count &+ 16)
                write(raster.width, raster.height, into: &bytes)
                unsafe bytes.append(contentsOf: memory.bindMemory(to: Byte.self))
                return bytes
            }
        }

        static func kept(_ width: Cardinal, _ height: Cardinal) -> [Byte] {
            var head: [Byte] = []
            write(width, height, into: &head)
            return head
        }

        static func write(_ width: Cardinal, _ height: Cardinal, into bytes: inout [Byte]) {
            UInt64(clamping: UInt(width)).bytes(into: &bytes, endianness: .little)
            UInt64(clamping: UInt(height)).bytes(into: &bytes, endianness: .little)
        }

        static func take(_ bytes: [Byte]) -> Motion.Take.Frame? {
            let (width, height) = (Cardinal(UInt(clamping: number(bytes, at: 0))), Cardinal(UInt(clamping: number(bytes, at: 8))))
            do throws(Motion.Take.Error) {
                return try Motion.Take.Frame(width: width, height: height, compressed: Array(bytes.dropFirst(16)))
            } catch {
                return nil
            }
        }

        static func movie(_ bytes: [Byte]) -> Raster<Pixel::Pixel.BGRA>? {
            guard bytes.count >= 16 else { return nil }
            let (width, height) = (Cardinal(UInt(clamping: number(bytes, at: 0))), Cardinal(UInt(clamping: number(bytes, at: 8))))
            do throws(Pixel::Pixel.BGRA.Error) {
                return try unsafe Raster(width: width, height: height, bytes: bytes.span.bytes.extracting(droppingFirst: 16))
            } catch {
                return nil
            }
        }

        public static func working(_ raster: Raster<Picture::Picture.Pixel>) -> [Byte] {
            kept(raster)
        }

        public static func working(_ bytes: [Byte], from offset: Ordinal) -> (raster: Raster<Picture::Picture.Pixel>, end: Int)? {
            guard let offset = Int(exactly: offset) else { return nil }
            let written = bytes.dropFirst(Swift.max(offset, 0))
            guard let width = UInt64(bytes: written.prefix(8), endianness: .little).flatMap(UInt.init(exactly:)),
                let height = UInt64(bytes: written.dropFirst(8).prefix(8), endianness: .little).flatMap(UInt.init(exactly:)),
                case (let count, false) = width.multipliedReportingOverflow(by: height),
                case (let size, false) = count.multipliedReportingOverflow(by: MemoryLayout<Picture::Picture.Pixel>.stride.magnitude),
                let size = Int(exactly: size)
            else { return nil }
            let values = written.dropFirst(16).prefix(Swift.max(size, 0))
            guard values.count == size else { return nil }
            let pixels = values.withUnsafeBytes { source in
                unsafe [Picture::Picture.Pixel](unsafeUninitializedCapacity: Int(clamping: count)) { target, initialized in
                    unsafe UnsafeMutableRawBufferPointer(target).copyMemory(from: source)
                    initialized = Int(clamping: count)
                }
            }
            do throws(Raster<Picture::Picture.Pixel>.Error) {
                return (try Raster(width: Cardinal(width), height: Cardinal(height), pixels: pixels), values.endIndex)
            } catch {
                return nil
            }
        }
    }
#endif

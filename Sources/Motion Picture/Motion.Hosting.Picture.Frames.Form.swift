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
            let offset = Int(bitPattern: offset)
            guard offset >= 0, offset <= bytes.count - 8 else { return .max }
            return UInt64(bytes: bytes[offset..<(offset + 8)], endianness: .little) ?? .max
        }

        static func kept<Pixel>(_ raster: Raster<Pixel>) -> [Byte] {
            var head: [Byte] = []
            UInt64(Int(clamping: raster.width)).bytes(into: &head, endianness: .little)
            UInt64(Int(clamping: raster.height)).bytes(into: &head, endianness: .little)
            return raster.pixels.withUnsafeBytes { memory in
                unsafe [Byte](unsafeUninitializedCapacity: head.count + memory.count) { target, count in
                    let into = UnsafeMutableRawBufferPointer(target)
                    head.withUnsafeBytes { unsafe into.copyMemory(from: $0) }
                    unsafe UnsafeMutableRawBufferPointer(rebasing: into[head.count...]).copyMemory(from: memory)
                    count = head.count + memory.count
                }
            }
        }

        static func kept(_ width: Cardinal, _ height: Cardinal) -> [Byte] {
            var head: [Byte] = []
            UInt64(Int(clamping: width)).bytes(into: &head, endianness: .little)
            UInt64(Int(clamping: height)).bytes(into: &head, endianness: .little)
            return head
        }

        static func take(_ bytes: [Byte]) -> Motion.Take.Frame? {
            guard bytes.count >= 16, let columns = UInt(exactly: number(bytes, at: 0)), let rows = UInt(exactly: number(bytes, at: 8)) else { return nil }
            do throws(Motion.Take.Error) {
                return try Motion.Take.Frame(width: Cardinal(columns), height: Cardinal(rows), compressed: Array(bytes[16...]))
            } catch {
                return nil
            }
        }

        static func movie(_ bytes: [Byte]) -> Raster<Pixel::Pixel.BGRA>? {
            guard bytes.count >= 16, let columns = UInt(exactly: number(bytes, at: 0)), let rows = UInt(exactly: number(bytes, at: 8)) else { return nil }
            do throws(Pixel::Pixel.BGRA.Error) {
                return try unsafe Raster(width: Cardinal(columns), height: Cardinal(rows), bytes: bytes.span.bytes.extracting(droppingFirst: 16))
            } catch {
                return nil
            }
        }

        public static func working(_ raster: Raster<Picture::Picture.Pixel>) -> [Byte] {
            kept(raster)
        }

        public static func working(_ bytes: [Byte], from offset: Ordinal) -> (raster: Raster<Picture::Picture.Pixel>, end: Int)? {
            let width = number(bytes, at: offset)
            let offset = Int(bitPattern: offset)
            let height = number(bytes, at: Ordinal(UInt(offset + 8)))
            let stride = MemoryLayout<Picture::Picture.Pixel>.stride
            let (count, overflow) = width.multipliedReportingOverflow(by: height)
            guard !overflow, count <= UInt64(Int.max / stride / 2) else { return nil }
            let start = offset + 16
            let end = start + Int(count) * stride
            guard end <= bytes.count else { return nil }
            let pixels = bytes.withUnsafeBytes { source in
                unsafe [Picture::Picture.Pixel](unsafeUninitializedCapacity: Int(count)) { target, initialized in
                    unsafe UnsafeMutableRawBufferPointer(target).copyMemory(from: UnsafeRawBufferPointer(rebasing: source[start..<end]))
                    initialized = Int(count)
                }
            }
            do throws(Raster<Picture::Picture.Pixel>.Error) {
                return (try Raster(width: Cardinal(UInt(width)), height: Cardinal(UInt(height)), pixels: pixels), end)
            } catch {
                return nil
            }
        }
    }
#endif

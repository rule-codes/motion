import Binary
public import Byte
import IETF_RFC_1951
import Integer
import NIST_FIPS_180
import Pixel
import Raster_Pixel
import Rate

extension Motion.Take {
    public enum Written {}
}

extension Motion.Take.Written {
    public static let signature: [Byte] = [0x8A, 0x4D, 0x54, 0x4B, 0x0D, 0x0A, 0x1A, 0x0A].map(Byte.init(bitPattern:))

    public static let version: UInt32 = 1

    static let head = 44
    static let entry = 48
    static let foot = 48
}

extension Motion.Take.Written {
    static func take(
        length: UInt64,
        reading read: @escaping @Sendable (UInt64, Int) throws(Motion.Take.Error) -> [Byte]
    ) throws(Motion.Take.Error) -> Motion.Take {
        let head = try read(0, Int(clamping: Swift.min(length, UInt64(clamping: Self.head))))
        guard head.starts(with: signature) else { throw .foreign }
        guard let version = UInt32(bytes: head.dropFirst(8).prefix(4), endianness: .little) else { throw .truncated }
        guard version == Self.version else { throw .version(version) }
        guard head.count == Self.head, case (let end, false) = length.subtractingReportingOverflow(UInt64(clamping: Self.foot)),
            end >= UInt64(clamping: Self.head &+ 8)
        else { throw .truncated }
        let foot = try exactly(read, end, Self.foot)
        guard foot.dropFirst(40).elementsEqual(signature) else { throw .truncated }
        guard let start = number(foot, at: 0), start >= UInt64(clamping: Self.head),
            case (let rest, false) = end.subtractingReportingOverflow(start), let size = Int(exactly: rest), size >= 8
        else { throw .index }
        let index = try exactly(read, start, size)
        var hasher = NIST.FIPS.`180`.SHA256.Hasher()
        hasher.update(head)
        hasher.update(index)
        guard foot.dropFirst(8).prefix(32).elementsEqual(hasher.finalize().bytes) else { throw .index }
        let entries = try stride(from: 8, to: index.count, by: entry).map { (place: Int) throws(Motion.Take.Error) -> Entry in
            let entry = index.dropFirst(place)
            guard let offset = number(entry, at: 0), offset >= UInt64(clamping: Self.head),
                let length = number(entry, at: 8), case (let last, false) = offset.addingReportingOverflow(length), last <= start,
                let length = Int(exactly: length),
                let digest = NIST.FIPS.`180`.Digest(bytes: Array(entry.dropFirst(16).prefix(32)))
            else { throw .index }
            return Entry(offset: offset, length: length, digest: digest)
        }
        guard let count = number(index, at: 0), count == UInt64(clamping: entries.count),
            let frequency = number(head, at: 12), let units = number(head, at: 20),
            let width = number(head, at: 28).flatMap(UInt.init(exactly:)), let height = number(head, at: 36).flatMap(UInt.init(exactly:)),
            case (let pixels, false) = width.multipliedReportingOverflow(by: height), pixels <= UInt.max >> 3
        else { throw .index }
        let rate: Rate
        do throws(Rate.Error) {
            rate = try Rate(Integer(frequency), per: Integer(units))
        } catch {
            throw .index
        }
        return take(entries, rate: rate, width: Cardinal(width), height: Cardinal(height), reading: read)
    }

    static func take(
        _ entries: [Entry],
        rate: Rate,
        width: Cardinal,
        height: Cardinal,
        reading read: @escaping @Sendable (UInt64, Int) throws(Motion.Take.Error) -> [Byte]
    ) -> Motion.Take {
        let frames = entries.enumerated().map { place, entry in
            let position = Ordinal(place.magnitude)
            return Motion.Take.Frame(width: width, height: height, digest: entry.digest) { () throws(Motion.Take.Error) -> Raster<Pixel.BGRA> in
                let compressed = try exactly(read, entry.offset, entry.length)
                return try raster(compressed, width: width, height: height, digest: entry.digest, at: position)
            }
        }
        return Motion.Take(frames: frames, rate: rate, width: width, height: height)
    }

    static func raster(
        _ compressed: [Byte],
        width: Cardinal,
        height: Cardinal,
        digest: NIST.FIPS.`180`.Digest,
        at position: Ordinal
    ) throws(Motion.Take.Error) -> Raster<Pixel.BGRA> {
        let raster: Raster<Pixel.BGRA>
        do throws(Motion.Take.Error) {
            raster = try Self.raster(compressed, width: width, height: height)
        } catch {
            throw .damaged(position)
        }
        guard Motion.Take.Frame.digest(of: raster) == digest else { throw .damaged(position) }
        return raster
    }

    static func raster(_ compressed: [Byte], width: Cardinal, height: Cardinal) throws(Motion.Take.Error) -> Raster<Pixel.BGRA> {
        let inflated: [Byte]
        do throws(IETF.RFC.`1951`.Error) {
            inflated = try IETF.RFC.`1951`.decompress(compressed)
        } catch {
            throw .damaged(.zero)
        }
        do throws(Pixel.BGRA.Error) {
            return try unsafe Raster(width: width, height: height, bytes: inflated.span.bytes)
        } catch {
            throw .damaged(.zero)
        }
    }

    static func compressed(_ raster: Raster<Pixel.BGRA>) -> [Byte] {
        let bytes = raster.pixels.withUnsafeBytes { source in
            unsafe source.withMemoryRebound(to: Byte.self) { bytes in unsafe [Byte](bytes) }
        }
        return IETF.RFC.`1951`.compress(bytes, level: .fast)
    }

    static func exactly(
        _ read: (UInt64, Int) throws(Motion.Take.Error) -> [Byte],
        _ offset: UInt64,
        _ count: Int
    ) throws(Motion.Take.Error) -> [Byte] {
        let bytes = try read(offset, count)
        guard bytes.count == count else { throw .truncated }
        return bytes
    }

    static func number(_ bytes: some Swift.Collection<Byte>, at offset: Int) -> UInt64? {
        UInt64(bytes: bytes.dropFirst(offset).prefix(8), endianness: .little)
    }
}

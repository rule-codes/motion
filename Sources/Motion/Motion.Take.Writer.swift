import Binary
public import Byte
public import NIST_FIPS_180

extension Motion.Take {
    public struct Writer: Sendable {
        public let rate: Rate

        public private(set) var width: Cardinal = .zero
        public private(set) var height: Cardinal = .zero

        let numerator: UInt64
        let denominator: UInt64
        var entries: [Written.Entry] = []
        var kept: [NIST.FIPS.`180`.Digest: Written.Entry] = [:]
        var end = UInt64(clamping: Written.head)

        public init(rate: Rate) throws(Motion.Take.Error) {
            guard let numerator = rate.frequency.numerator.exactly(UInt64.self),
                let denominator = rate.frequency.denominator.exactly(UInt64.self)
            else { throw .rate }
            self.rate = rate
            self.numerator = numerator
            self.denominator = denominator
        }
    }
}

extension Motion.Take.Writer {
    public var count: Int { entries.count }

    public mutating func append(_ frame: Motion.Take.Frame) throws(Motion.Take.Error) -> [Byte] {
        if entries.isEmpty {
            (width, height) = (frame.width, frame.height)
        } else if frame.width != width || frame.height != height {
            throw .size(Ordinal(UInt(entries.count)))
        }
        if let entry = kept[frame.digest] {
            entries.append(entry)
            return []
        }
        let compressed = if let made = frame.compressed { made } else { Motion.Take.Written.compressed(try frame.raster()) }
        let entry = Motion.Take.Written.Entry(offset: end, length: compressed.count, digest: frame.digest)
        kept[frame.digest] = entry
        entries.append(entry)
        end &+= UInt64(clamping: compressed.count)
        return opening() + compressed
    }

    public func tail() -> [Byte] {
        var index: [Byte] = []
        index.reserveCapacity(8 &+ entries.count &* Motion.Take.Written.entry)
        UInt64(entries.count).bytes(into: &index, endianness: .little)
        for entry in entries {
            entry.offset.bytes(into: &index, endianness: .little)
            UInt64(clamping: entry.length).bytes(into: &index, endianness: .little)
            index += entry.digest.bytes
        }
        var hasher = NIST.FIPS.`180`.SHA256.Hasher()
        hasher.update(head)
        hasher.update(index)
        var foot: [Byte] = []
        end.bytes(into: &foot, endianness: .little)
        foot += hasher.finalize().bytes
        foot += Motion.Take.Written.signature
        return (entries.isEmpty ? head : []) + index + foot
    }

    public func take(reading read: @escaping @Sendable (_ offset: UInt64, _ count: Int) throws(Motion.Take.Error) -> [Byte]) -> Motion.Take {
        Motion.Take.Written.take(entries, rate: rate, width: width, height: height, reading: read)
    }
}

extension Motion.Take.Writer {
    var head: [Byte] {
        var head = Motion.Take.Written.signature
        Motion.Take.Written.version.bytes(into: &head, endianness: .little)
        for number in [numerator, denominator, UInt64(clamping: UInt(width)), UInt64(clamping: UInt(height))] {
            number.bytes(into: &head, endianness: .little)
        }
        return head
    }

    func opening() -> [Byte] {
        entries.count == 1 ? head : []
    }
}

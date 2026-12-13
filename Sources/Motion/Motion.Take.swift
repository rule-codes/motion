public import Byte
public import Pixel
public import Raster
public import Rate
public import Rational

extension Motion {
    public struct Take: Sendable, Hashable {
        public let rate: Rate

        public let width: Cardinal
        public let height: Cardinal

        public let frames: [Frame]

        public init(_ frames: [Frame], rate: Rate) throws(Error) {
            (self.width, self.height) = try Self.size(of: frames)
            self.rate = rate
            self.frames = frames
        }

        public init(_ rasters: [Raster<Pixel.BGRA>], rate: Rate) throws(Error) {
            let frames = rasters.map { Frame($0) }
            (self.width, self.height) = try Self.size(of: frames)
            self.rate = rate
            self.frames = frames
        }

        init(frames: [Frame], rate: Rate, width: Cardinal, height: Cardinal) {
            self.rate = rate
            self.width = width
            self.height = height
            self.frames = frames
        }
    }
}

extension Motion.Take {
    public func position(at instant: Rational, outside: Edge = .empty) -> Ordinal? {
        guard let end = frames.indices.last else { return nil }
        let last = UInt(end)
        guard instant >= .zero else { return outside == .extend ? .zero : nil }
        guard let index = rate.index(at: instant).exactly(UInt.self), index <= last else { return outside == .extend ? Ordinal(last) : nil }
        return Ordinal(index)
    }

    public func frame(at instant: Rational, outside: Edge = .empty) -> Frame? {
        position(at: instant, outside: outside).map { frames[Int(bitPattern: $0)] }
    }
}

extension Motion.Take {
    public func written() throws(Error) -> [Byte] {
        var writer = try Writer(rate: rate)
        var bytes: [Byte] = []
        for frame in frames {
            bytes += try writer.append(frame)
        }
        return bytes + writer.tail()
    }

    public init(written bytes: [Byte]) throws(Error) {
        self = try Written.take(length: UInt64(bytes.count)) { (offset: UInt64, count: Int) throws(Error) -> [Byte] in
            let start = Int(clamping: Swift.min(offset, UInt64(bytes.count)))
            return Array(bytes[start..<Swift.min(start + count, bytes.count)])
        }
    }

    public init(
        length: UInt64,
        reading read: @escaping @Sendable (_ offset: UInt64, _ count: Int) throws(Error) -> [Byte]
    ) throws(Error) {
        self = try Written.take(length: length, reading: read)
    }
}

extension Motion.Take {
    static func size(of frames: [Frame]) throws(Error) -> (Cardinal, Cardinal) {
        let width = frames.first?.width ?? .zero
        let height = frames.first?.height ?? .zero
        if let wrong = frames.firstIndex(where: { $0.width != width || $0.height != height }) {
            throw .size(Ordinal(UInt(wrong)))
        }
        return (width, height)
    }
}

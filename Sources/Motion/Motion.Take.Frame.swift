public import Byte
public import NIST_FIPS_180_4
public import Pixel
public import Raster

extension Motion.Take {
    public struct Frame: Sendable {
        public let width: Cardinal
        public let height: Cardinal
        public let digest: NIST.FIPS.`180`.`4`.Digest
        let pixels: Pixels

        public init(_ raster: Raster<Pixel.BGRA>) {
            self.init(raster, digest: Self.digest(of: raster))
        }

        init(_ raster: Raster<Pixel.BGRA>, digest: NIST.FIPS.`180`.`4`.Digest) {
            self.width = raster.width
            self.height = raster.height
            self.digest = digest
            self.pixels = .held(raster)
        }

        init(
            width: Cardinal,
            height: Cardinal,
            digest: NIST.FIPS.`180`.`4`.Digest,
            reading: @escaping @Sendable () throws(Motion.Take.Error) -> Raster<Pixel.BGRA>
        ) {
            self.width = width
            self.height = height
            self.digest = digest
            self.pixels = .read(reading)
        }

        public init(compressing raster: Raster<Pixel.BGRA>) {
            self.width = raster.width
            self.height = raster.height
            self.digest = Self.digest(of: raster)
            self.pixels = .compressed(Motion.Take.Written.compressed(raster))
        }

        public init(width: Cardinal, height: Cardinal, compressed: [Byte]) throws(Motion.Take.Error) {
            let raster = try Motion.Take.Written.raster(compressed, width: width, height: height)
            self.width = width
            self.height = height
            self.digest = Self.digest(of: raster)
            self.pixels = .compressed(compressed)
        }
    }
}

extension Motion.Take.Frame {
    public func raster() throws(Motion.Take.Error) -> Raster<Pixel.BGRA> {
        switch pixels {
        case .held(let raster): raster
        case .read(let reading): try reading()
        case .compressed(let bytes): try Motion.Take.Written.raster(bytes, width: width, height: height, digest: digest, at: .zero)
        }
    }

    public var held: Raster<Pixel.BGRA>? {
        if case .held(let raster) = pixels { raster } else { nil }
    }

    public var compressed: [Byte]? {
        if case .compressed(let bytes) = pixels { bytes } else { nil }
    }

    static func digest(of raster: Raster<Pixel.BGRA>) -> NIST.FIPS.`180`.`4`.Digest {
        var hasher = NIST.FIPS.`180`.`4`.SHA256.Hasher()
        let size = (UInt64(Int(clamping: raster.width)).littleEndian, UInt64(Int(clamping: raster.height)).littleEndian)
        withUnsafeBytes(of: size) { bytes in
            unsafe hasher.update(.init(_unsafeBytes: bytes))
        }
        raster.pixels.withUnsafeBytes { bytes in
            unsafe hasher.update(.init(_unsafeBytes: bytes))
        }
        return hasher.finalize()
    }
}

extension Motion.Take.Frame: Hashable {
    public static func == (first: Self, second: Self) -> Bool {
        first.digest == second.digest
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(digest)
    }
}

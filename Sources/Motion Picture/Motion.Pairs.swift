#if Picture
    public import Motion
    public import Picture
    import Picture_CPU
    import Picture_PNG
    import Pixel

    extension Motion {
        public struct Pairs: Sendable {
            public var width: Cardinal

            public var height: Cardinal

            public var columns: Cardinal

            public var gap: Cardinal

            public var fill: Picture::Picture.Color

            public var label: Label?

            public init(
                width: Cardinal,
                height: Cardinal,
                columns: Cardinal = 2,
                gap: Cardinal = 8,
                fill: Picture::Picture.Color = Picture::Picture.Color(gray: 0.12),
                label: Label? = nil
            ) {
                self.width = width
                self.height = height
                self.columns = columns
                self.gap = gap
                self.fill = fill
                self.label = label
            }
        }
    }

    extension Motion.Pairs {
        public static func instants(every step: Rational, before end: Rational, count: Cardinal) -> [[Rational]] {
            guard end > .zero else { return [] }
            let all: [Rational] =
                step > .zero
                ? Swift.Array(Swift.sequence(first: Rational.zero) { $0 + step }.prefix { $0 < end })
                : [.zero]
            let size = Swift.max(Int(clamping: count), 1)
            return Swift.stride(from: 0, to: all.count, by: size).map { Swift.Array(all[$0..<Swift.min($0 + size, all.count)]) }
        }

        public func sheet(_ pairs: [Pair], renderer: Picture::Picture.Renderer? = nil) throws(Error) -> Raster<Picture::Picture.Pixel> {
            let tiles = try pairs.map { pair throws(Error) in try tile(pair, renderer: renderer) }
            do throws(Raster<Picture::Picture.Pixel>.Error) {
                return try Raster(tiling: tiles, columns: Swift.max(columns, 1), gap: gap, fill: fill.pixel)
            } catch {
                throw .sheet(error)
            }
        }

        public func png(_ pairs: [Pair], renderer: Picture::Picture.Renderer? = nil) throws(Error) -> [Byte] {
            let sheet = try sheet(pairs, renderer: renderer)
            do throws(W3C.PNG.Image.Error) {
                return W3C.PNG.serialize(try W3C.PNG.Image(sheet), filter: .fixed(.up), level: .fast)
            } catch {
                throw .png(error)
            }
        }

        func tile(_ pair: Pair, renderer: Picture::Picture.Renderer?) throws(Error) -> Raster<Picture::Picture.Pixel> {
            let frames: Raster<Picture::Picture.Pixel>
            do throws(Raster<Picture::Picture.Pixel>.Error) {
                frames = try Raster(tiling: [frame(pair.reference), frame(pair.other)], columns: 2, gap: gap, fill: fill.pixel)
            } catch {
                throw .sheet(error)
            }
            guard let label else { return frames }
            var row = Raster<Picture::Picture.Pixel>(width: frames.width, height: label.height, repeating: fill.pixel)
            let written = try label.picture(of: pair.time)
            do throws(Picture::Picture.Renderer.Error) {
                try (renderer ?? Motion.Hosting.Picture.kept).render(written, into: &row)
            } catch {
                throw .renderer(error)
            }
            do throws(Raster<Picture::Picture.Pixel>.Error) {
                return try Raster(tiling: [row, frames], columns: 1, fill: fill.pixel)
            } catch {
                throw .sheet(error)
            }
        }

        func frame(_ raster: Raster<Pixel::Pixel.BGRA>?) -> Raster<Picture::Picture.Pixel> {
            guard let raster else { return Raster(width: width, height: height, repeating: fill.pixel) }
            let linear = raster.map { pixel in Picture::Picture.Pixel(pixel) }
            return Motion.Hosting.Picture.Frames.shrunk(linear, width: width, height: height)
        }
    }

    extension Motion.Pairs: Swift.Equatable {}
    extension Motion.Pairs: Swift.Hashable {}
#endif

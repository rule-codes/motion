#if Picture
    public import Motion
    public import Picture
    import Picture_CPU
    import Picture_PNG
    import Pixel
    import Product_Macro

    extension Motion {
        @Memberwise
        public struct Pairs: Sendable {
            public var width: Cardinal

            public var height: Cardinal

            public var columns: Cardinal = 2

            public var gap: Cardinal = 8

            public var fill: Picture::Picture.Color = Picture::Picture.Color(gray: 0.12)

            public var label: Label?
        }
    }

    extension Motion.Pairs {
        public static func instants(every step: Rational, before end: Rational, count: Cardinal) -> [[Rational]] {
            guard end > .zero else { return [] }
            let size = Swift.max(Int(clamping: count), 1)
            var sheets: [[Rational]] = []
            var sheet: [Rational] = [.zero]
            var instant = step
            while step > .zero, instant < end {
                if sheet.count == size {
                    sheets.append(sheet)
                    sheet = []
                }
                sheet.append(instant)
                instant += step
            }
            return sheets + [sheet]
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
                frames = try Raster(tiling: [try frame(pair.reference), try frame(pair.other)], columns: 2, gap: gap, fill: fill.pixel)
            } catch {
                throw .sheet(error)
            }
            guard let label else { return frames }
            let written = try label.picture(of: pair.time)
            var row: Raster<Picture::Picture.Pixel>
            do throws(Raster<Picture::Picture.Pixel>.Error) {
                row = try Raster(width: frames.width, height: label.height, repeating: fill.pixel)
            } catch {
                throw .sheet(error)
            }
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

        func frame(_ raster: Raster<Pixel::Pixel.BGRA>?) throws(Raster<Picture::Picture.Pixel>.Error) -> Raster<Picture::Picture.Pixel> {
            let shrunk = raster.flatMap { raster in
                Motion.Hosting.Picture.Frames.shrunk(raster.map { pixel in Picture::Picture.Pixel(pixel) }, width: width, height: height)
            }
            return if let shrunk { shrunk } else { try Raster(width: width, height: height, repeating: fill.pixel) }
        }
    }

    extension Motion.Pairs: Swift.Equatable {}
    extension Motion.Pairs: Swift.Hashable {}
#endif

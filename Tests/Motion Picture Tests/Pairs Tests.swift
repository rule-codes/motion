#if Picture
    import Byte
    import Foundation
    import Motion
    import Motion_Picture
    #if Encoding && canImport(AVFoundation)
        import Motion_AVFoundation
    #endif
    import Picture
    import Picture_Coder
    import Picture_PNG
    import Test_Apple
    import Standard_Library_Extensions_Test_Support
    import Testing

    @Suite(.hang, .deadline(.seconds(180)), .scratch) struct `Pairs Tests` {
        typealias Tests = `Picture Tests`

        @Test func `the instants are every step from zero before the end, in sheets of a count`() throws {
            let tenth = try Rational(numerator: 1, denominator: 10)
            let sheets = Motion.Pairs.instants(every: tenth, before: try Rational(numerator: 1, denominator: 2), count: 2)
            #expect(sheets == [[0, tenth], [tenth * 2, tenth * 3], [tenth * 4]])
            #expect(Motion.Pairs.instants(every: tenth, before: 0, count: 2) == [])
            #expect(Motion.Pairs.instants(every: 0, before: 1, count: 2) == [[0]])
            #expect(Motion.Pairs.instants(every: tenth, before: tenth * 3, count: 0) == [[0], [tenth], [tenth * 2]])
            #expect(Motion.Pairs.instants(every: tenth, before: tenth * 3, count: .max) == [[0, tenth, tenth * 2]])
        }

        @Test func `a label writes the instant in seconds with two decimals above its pair, in the font given`() throws {
            let font = Tests.boxes
            let pixel = try #require(Pixel.BGRA(blue: 0, green: 0, red: 0, alpha: 255))
            let black = try Raster(width: 64, height: 36, repeating: pixel)
            let layout = Motion.Pairs(width: 64, height: 36, label: Motion.Pairs.Label(font: font, size: 16))
            let sheet = try layout.sheet([Motion.Pairs.Pair(time: 0, reference: black, other: black)])
            #expect(sheet.width == 136 && sheet.height == 56)
            let row = (0..<20).flatMap { y in (0..<136).compactMap { x in sheet[x: Ordinal(UInt(x)), y: Ordinal(UInt(y))] } }
            #expect(row.contains { Picture.Color($0).red > 0.5 })
        }

        @Test func `a label whose size no text can have, or that is taller than any raster, is an error`() throws {
            let pair = Motion.Pairs.Pair(time: 0, reference: nil, other: nil)
            func sheet(_ size: Double) throws -> Raster<Picture.Pixel> {
                try Motion.Pairs(width: 4, height: 4, label: Motion.Pairs.Label(font: Tests.boxes, size: size)).sheet([pair])
            }
            for size in [Double.nan, .infinity, -.infinity, -16, 0] {
                #expect(throws: Motion.Pairs.Error.label(.size)) { try sheet(size) }
            }
            #expect(throws: Motion.Pairs.Error.sheet(.count)) { try sheet(1e300) }
        }

        @Test func `a sheet too wide or too high for any raster, one without pixels as a PNG, and a label nothing draws are errors`() throws {
            let empty = Motion.Pairs.Pair(time: 0, reference: nil, other: nil)
            let half = Cardinal(UInt(Int.max / 2))
            #expect(throws: Motion.Pairs.Error.sheet(.count)) { try Motion.Pairs(width: 1, height: 1, gap: .max).sheet([empty]) }
            #expect(throws: Motion.Pairs.Error.sheet(.count)) { try Motion.Pairs(width: 0, height: 0, gap: half).sheet([empty, empty]) }
            #expect(throws: Motion.Pairs.Error.png(.dimensions)) { try Motion.Pairs(width: 1, height: 1).png([]) }
            let label = Motion.Pairs.Label(font: Tests.boxes)
            #expect(throws: Motion.Pairs.Error.renderer(.absent)) { try Motion.Pairs(width: 1, height: 1, label: label).sheet([empty], renderer: .absent) }
            let blank = Picture.Renderer(render: { (_: borrowing Picture, _: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error) in })
            let tall = Motion.Pairs.Label(font: Tests.boxes, size: Double(Int.max - 16384) / 1.25)
            #expect(throws: Motion.Pairs.Error.sheet(.count)) { try Motion.Pairs(width: 0, height: 65536, gap: 0, label: tall).sheet([empty], renderer: blank) }
        }

        @Test func `a taken frame whose pixels are no colours or whose size no raster has is refused`() throws {
            func read(_ width: UInt64, _ height: UInt64, _ pixels: [UInt8]) throws -> Motion.Take.Frame {
                var writer = Picture.Coder.Writer()
                writer.number(width)
                writer.number(height)
                for byte in pixels { writer.tag(byte) }
                var reader = Picture.Coder.Reader(writer.bytes[...])
                return try Motion.Take.Frame(from: &reader)
            }
            #expect(try read(1, 1, [1, 2, 3, 4]).width == 1)
            #expect(throws: Picture.Coder.Error.invalid("Motion.Take.Frame pixels")) { try read(1, 1, [9, 0, 0, 4]) }
            #expect(throws: Picture.Coder.Error.invalid("Motion.Take.Frame pixels")) { try read(0, .max, []) }
            #expect(throws: Picture.Coder.Error.ended) { try read(.max, 2, [1, 2, 3, 4]) }
        }

        @Test func `a taken frame whose pixels cannot be read is not written`() throws {
            let pixel = try #require(Pixel.BGRA(blue: 10, green: 20, red: 30, alpha: 255))
            var bytes = try Motion.Take([Raster(width: 3, height: 2, repeating: pixel)], rate: .thirty).written()
            bytes[50] = Byte(bitPattern: ~bytes[50].bitPattern)
            let frame = try #require(try Motion.Take(written: bytes).frames.first)
            var writer = Picture.Coder.Writer()
            #expect(throws: Picture.Coder.Error.unwritable("Motion.Take.Frame, whose pixels could not be read")) { try frame.write(into: &writer) }
        }

        @Test func `a sheet of two rasters to a pair sets them side by side, two pairs to a row, and fills what is missing`() throws {
            let red = try Raster(width: 64, height: 36, repeating: try #require(Pixel.BGRA(blue: 0, green: 0, red: 220, alpha: 255)))
            let blue = try Raster(width: 64, height: 36, repeating: try #require(Pixel.BGRA(blue: 220, green: 0, red: 0, alpha: 255)))
            let tenth = try Rational(numerator: 1, denominator: 10)
            let pairs = [
                Motion.Pairs.Pair(time: 0, reference: red, other: blue),
                Motion.Pairs.Pair(time: tenth, reference: red, other: blue),
                Motion.Pairs.Pair(time: tenth * 2, reference: red, other: nil),
            ]
            let layout = Motion.Pairs(width: 32, height: 18, columns: 2, gap: 4)
            let sheet = try layout.sheet(pairs)
            #expect(sheet.width == 140 && sheet.height == 40)
            let tiles: [(x: UInt, y: UInt, red: Float, blue: Float)] = [(16, 9, 220, 0), (52, 9, 0, 220), (88, 9, 220, 0), (124, 9, 0, 220), (16, 31, 220, 0)]
            for tile in tiles {
                let color = Picture.Color(try #require(sheet[x: Ordinal(tile.x), y: Ordinal(tile.y)]))
                #expect(abs(color.red * 255 - tile.red) < 12 && abs(color.blue * 255 - tile.blue) < 12, "tile at \(tile.x), \(tile.y)")
            }
            let gray = Picture.Color(gray: 0.12)
            #expect(sheet[x: 52, y: 31] == gray.pixel)
            #expect(sheet[x: 34, y: 9] == gray.pixel)
            let png = try layout.png(pairs)
            #expect(Array(png.prefix(4)) == [Byte](bitPatterns: [0x89, 0x50, 0x4E, 0x47] as [UInt8]))
        }

        @Test func `a taken frame read back from its drawing is the frame, and one cut short is refused`() throws {
            let pixel = try #require(Pixel.BGRA(blue: 10, green: 20, red: 30, alpha: 255))
            let frame = try Motion.Take.Frame(Raster(width: 3, height: 2, repeating: pixel))
            var writer = Picture.Coder.Writer()
            try frame.write(into: &writer)
            var reader = Picture.Coder.Reader(writer.bytes[...])
            #expect(try Motion.Take.Frame(from: &reader) == frame)
            #expect(Motion.Take.Frame.kind == "Motion.Take.Frame")
            var short = Picture.Coder.Reader(writer.bytes.dropLast())
            #expect(throws: Picture.Coder.Error.self) { try Motion.Take.Frame(from: &short) }
        }

        #if Encoding && canImport(AVFoundation)
            static func movie(blue: UInt8, green: UInt8, red: UInt8, frames: Cardinal) async throws -> URL {
                let url = Scratch.url(".mp4")
                let pixel = try #require(Pixel.BGRA(blue: blue, green: green, red: red, alpha: 255))
                let raster = try Raster(width: 64, height: 36, repeating: pixel)
                try await Motion.Encoding(Motion.Format(width: 64, height: 36, rate: .thirty)).write(frames: frames, to: url.file) { _ in raster }
                return url
            }

            static func pairs(_ reference: Motion.Decoding, _ other: Motion.Decoding, at instants: [Rational]) async throws -> [Motion.Pairs.Pair] {
                let left = try await reference.frames(at: instants)
                let right = try await other.frames(at: instants)
                return zip(instants, zip(left, right)).map { Motion.Pairs.Pair(time: $0, reference: $1.0, other: $1.1) }
            }

            static func near(_ pixel: Picture.Pixel, red: Float, green: Float, blue: Float) -> Bool {
                let color = Picture.Color(pixel)
                return abs(color.red * 255 - red) < 12 && abs(color.green * 255 - green) < 12 && abs(color.blue * 255 - blue) < 12
            }

            @Test func `a sheet of two movies sets each pair side by side, two pairs to a row, and fills what a movie lacks`() async throws {
                let reference = try await Motion.Decoding((try await Self.movie(blue: 0, green: 0, red: 220, frames: 9)).file)
                let other = try await Motion.Decoding((try await Self.movie(blue: 220, green: 0, red: 0, frames: 6)).file)
                let tenth = try Rational(numerator: 1, denominator: 10)
                let pairs = try await Self.pairs(reference, other, at: [0, tenth, tenth * 2])
                #expect(pairs[2].reference != nil && pairs[2].other == nil)
                let layout = Motion.Pairs(width: 32, height: 18, columns: 2, gap: 4)
                let sheet = try layout.sheet(pairs)
                #expect(sheet.width == 140 && sheet.height == 40)
                let gray = Picture.Color(gray: 0.12)
                let tiles: [(x: UInt, y: UInt, red: Float, blue: Float)] = [(16, 9, 220, 0), (52, 9, 0, 220), (88, 9, 220, 0), (124, 9, 0, 220), (16, 31, 220, 0)]
                for tile in tiles {
                    #expect(try Self.near(#require(sheet[x: Ordinal(tile.x), y: Ordinal(tile.y)]), red: tile.red, green: 0, blue: tile.blue), "tile at \(tile.x), \(tile.y)")
                }
                #expect(sheet[x: 52, y: 31] == gray.pixel)
                #expect(sheet[x: 34, y: 9] == gray.pixel)
                let png = try layout.png(pairs)
                #expect(Array(png.prefix(4)) == [Byte](bitPatterns: [0x89, 0x50, 0x4E, 0x47] as [UInt8]))
            }
        #endif
    }
#endif

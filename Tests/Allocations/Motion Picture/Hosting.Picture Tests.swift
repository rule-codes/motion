#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Motion_Picture
    import Testing

    extension Allocations {
        static func pictureRectangle(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ color: Picture.Color) -> Picture.Element {
            let corners: [Picture.Plane.Point<2>] = [.init([x, y]), .init([x + width, y]), .init([x + width, y + height]), .init([x, y + height])]
            let sides = zip(corners, corners.dropFirst() + corners.prefix(1)).map { start, end in
                Picture.Plane.Path.Segment.line(.init(start: start, end: end))
            }
            let path = Picture.Plane.Path(subpaths: [.init(start: corners[0], segments: sides, isClosed: true)])
            return .shape(Picture.Shape(path, fill: .init(.solid(color))))
        }

        static let pictureDrawn: Picture = [pictureRectangle(1, 1, 4, 3, Picture.Color(red: 0.8, green: 0.2, blue: 0.1))]

        @Test
        func `Motion.Hosting.Picture.raster(_:width:height:over:renderer:) draws the frame`() {
            // CEILING: the working raster, the renderer's state and the frame's pixels.
            Self.record("Motion.Hosting.Picture.raster(_:width:height:over:renderer:)", expected: 40) {
                do throws(Picture.Renderer.Error) { Benchmark.consume(try Motion.Hosting.Picture.raster(Self.pictureDrawn, width: 8, height: 6)) } catch { Issue.record(error) }
            }
        }
    }
#endif

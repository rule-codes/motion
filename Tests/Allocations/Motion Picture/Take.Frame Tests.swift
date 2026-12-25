#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Matrix
    import Motion_Picture
    import Picture_CPU
    import Picture_Coder
    import Testing

    extension Allocations {
        static let pictureRaster: Raster<Pixel.BGRA> = {
            do throws(Pixel.BGRA.Error) { return try Raster<Pixel.BGRA>(width: 4, height: 2, bytes: [UInt8](repeating: 255, count: 32)) } catch { preconditionFailure("\(error)") }
        }()
        static let pictureFrame = Motion.Take.Frame(pictureRaster)
        static let pictureTake: Motion.Take = {
            do throws(Motion.Take.Error) { return try Motion.Take([pictureFrame, Motion.Take.Frame(pictureRaster)], rate: .thirty) } catch { preconditionFailure("\(error)") }
        }()
        static let pictureCoded: [Byte] = {
            var writer = Picture.Coder.Writer()
            do throws(Picture.Coder.Error) { try pictureFrame.write(into: &writer) } catch { preconditionFailure("\(error)") }
            return writer.bytes
        }()

        @Test
        func `Motion.Take.Frame.kind allocates nothing`() {
            Self.record("Motion.Take.Frame.kind", expected: 0) { Benchmark.consume(Motion.Take.Frame.kind) }
        }

        @Test
        func `Motion.Take.Frame.write(into:) writes the pixels`() {
            // CEILING: the writer's bytes grow.
            Self.record("Motion.Take.Frame.write(into:)", expected: 3) {
                var writer = Picture.Coder.Writer()
                do throws(Picture.Coder.Error) { try Self.pictureFrame.write(into: &writer) } catch { Issue.record(error) }
                Benchmark.consume(writer)
            }
        }

        @Test
        func `Motion.Take.Frame.init(from:) reads the pixels`() {
            // CEILING: the bytes taken out and the raster's pixels.
            Self.record("Motion.Take.Frame.init(from:)", expected: 3) {
                var reader = Picture.Coder.Reader(Self.pictureCoded[...])
                do throws(Picture.Coder.Error) { Benchmark.consume(try Motion.Take.Frame(from: &reader)) } catch { Issue.record(error) }
            }
        }

        @Test
        func `Motion.Take.Frame.raster(through:) makes the working raster`() {
            // CEILING: the raster's working pixels.
            Self.record("Motion.Take.Frame.raster(through:)", expected: 3) {
                do throws(Picture.Renderer.Error) { Benchmark.consume(try Self.pictureFrame.raster(through: .cpu)) } catch { Issue.record(error) }
            }
        }

        @Test
        func `Picture.init(_:placement:sampling:edge:) of a transform places the frame`() {
            // CEILING: the corners, the path and the picture's elements.
            Self.record("Picture.init(_: Motion.Take.Frame, placement: Picture.Transform, sampling: Raster<Picture.Pixel>.Sampling, edge: Raster<Picture.Pixel>.Edge)", expected: 10) {
                Benchmark.consume(Picture(Self.pictureFrame))
            }
        }

        @Test
        func `Picture.init(_:placement:sampling:edge:) of a matrix places the frame`() {
            // CEILING: the corners, the path and the picture's elements.
            Self.record("Picture.init(_: Motion.Take.Frame, placement: Matrix<3, 3, Double>, sampling: Raster<Picture.Pixel>.Sampling, edge: Raster<Picture.Pixel>.Edge)", expected: 10) {
                Benchmark.consume(Picture(Self.pictureFrame, placement: Matrix<3, 3, Double>(Picture.Transform.identity)))
            }
        }

        @Test
        func `Picture.init(_:at:outside:placement:sampling:edge:) of a transform places the frame`() {
            // CEILING: the corners, the path and the picture's elements.
            Self.record(
                "Picture.init(_: Motion.Take, at: Rational, outside: Motion.Take.Edge, placement: Picture.Transform, sampling: Raster<Picture.Pixel>.Sampling, edge: Raster<Picture.Pixel>.Edge)",
                expected: 13
            ) { Benchmark.consume(Picture(Self.pictureTake, at: .zero)) }
        }

        @Test
        func `Picture.init(_:at:outside:placement:sampling:edge:) of a matrix places the frame`() {
            // CEILING: the corners, the path and the picture's elements.
            Self.record(
                "Picture.init(_: Motion.Take, at: Rational, outside: Motion.Take.Edge, placement: Matrix<3, 3, Double>, sampling: Raster<Picture.Pixel>.Sampling, edge: Raster<Picture.Pixel>.Edge)",
                expected: 13
            ) {
                Benchmark.consume(Picture(Self.pictureTake, at: .zero, placement: Matrix<3, 3, Double>(Picture.Transform.identity)))
            }
        }
    }
#endif

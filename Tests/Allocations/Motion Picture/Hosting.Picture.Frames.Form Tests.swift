#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Motion_Picture
    import Picture_PNG
    import Testing

    extension Allocations {
        @Test
        func `Motion.Hosting.Picture.Frames.Form.init(name:make:encoded:bytes:frame:) allocates nothing`() {
            Self.record("Motion.Hosting.Picture.Frames.Form.init(name:make:encoded:bytes:frame:)", expected: 0) {
                Benchmark.consume(Motion.Hosting.Picture.Frames.Form<Ordinal>(name: nil, make: { position, _ in position }, bytes: { _ in nil }, frame: { _ in nil }))
            }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.Form.init(_:) is counted`() {
            // CEILING: the two closures that keep nothing capture the generic frame type.
            Self.record("Motion.Hosting.Picture.Frames.Form.init(_:)", expected: 2) { Benchmark.consume(Motion.Hosting.Picture.Frames.Form<Ordinal> { position, _ in position }) }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.Form.movie allocates nothing`() {
            Self.record("Motion.Hosting.Picture.Frames.Form.movie", expected: 0) { Benchmark.consume(Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>.movie) }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.Form.deflated allocates nothing`() {
            Self.record("Motion.Hosting.Picture.Frames.Form.deflated", expected: 0) { Benchmark.consume(Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>.deflated) }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.Form.buffer allocates nothing`() {
            Self.record("Motion.Hosting.Picture.Frames.Form.buffer", expected: 0) { Benchmark.consume(Motion.Hosting.Picture.Frames.Form<Raster<Pixel.BGRA>>.buffer) }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.Form.take allocates nothing`() {
            Self.record("Motion.Hosting.Picture.Frames.Form.take", expected: 0) { Benchmark.consume(Motion.Hosting.Picture.Frames.Form<Motion.Take.Frame>.take) }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.Form.png allocates nothing`() {
            Self.record("Motion.Hosting.Picture.Frames.Form.png", expected: 0) { Benchmark.consume(Motion.Hosting.Picture.Frames.Form<Result<[Byte], W3C.PNG.Image.Error>>.png) }
        }

        @Test
        func `Motion.Hosting.Picture.Frames.Form.working(_:_:) makes the form`() {
            // CEILING: the closure's context holding the name and the transform.
            Self.record("Motion.Hosting.Picture.Frames.Form.working(_:_:)", expected: 2) { Benchmark.consume(Motion.Hosting.Picture.Frames.Form<Raster<Picture.Pixel>>.working("same") { $0 }) }
        }
    }
#endif

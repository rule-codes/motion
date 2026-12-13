#if Window && canImport(ScreenCaptureKit)
    import Motion

    extension Motion.Hosting.Capture {
        package struct Failure: Swift.Error, Sendable {
            package let reason: Swift.String
        }
    }
#endif

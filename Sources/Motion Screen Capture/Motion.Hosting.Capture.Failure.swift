#if Window && canImport(ScreenCaptureKit)
    package import Motion

    extension Motion.Hosting.Capture {
        /// Why ScreenCaptureKit gave no window or no capture, in its own words or ours.
        package struct Failure: Swift.Error, Sendable {
            package let reason: Swift.String
        }
    }
#endif

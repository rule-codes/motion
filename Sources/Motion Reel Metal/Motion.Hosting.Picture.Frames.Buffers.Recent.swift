#if Metal && canImport(Metal) && canImport(AVFoundation)
    import Motion
    import Motion_AVFoundation
    import Motion_Picture

    extension Motion.Hosting.Picture.Frames.Buffers {
        enum Recent {
            case drawing([CheckedContinuation<Drawn, Never>])
            case drawn(Motion.Encoding.Frame)
        }
    }
#endif

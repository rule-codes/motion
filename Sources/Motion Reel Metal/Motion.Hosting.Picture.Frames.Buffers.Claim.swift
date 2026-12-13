#if Metal && canImport(Metal) && canImport(AVFoundation)
    import Motion
    import Motion_AVFoundation
    import Motion_Picture

    extension Motion.Hosting.Picture.Frames.Buffers {
        enum Claim {
            case owner
            case drawn(Drawn)
        }
    }
#endif

#if Timeline
    #if Metal && canImport(Metal) && canImport(AVFoundation)
        import Motion
        import Motion_Encoding
        import Motion_Picture

        extension Motion.Hosting.Picture.Frames.Buffers {
            /// What a frame finds of its picture: its to draw, or the frame drawn of it, or why that failed.
            enum Claim {
                case owner
                case drawn(Drawn)
            }
        }
    #endif
#endif

#if Timeline
    #if Metal && canImport(Metal) && canImport(AVFoundation)
        import Motion
        import Motion_Encoding
        import Motion_Picture

        extension Motion.Hosting.Picture.Frames.Buffers {
            /// A picture being drawn, with the frames waiting for it, or drawn, with its frame.
            enum Recent {
                case drawing([CheckedContinuation<Drawn, Never>])
                case drawn(Motion.Encoding.Frame)
            }
        }
    #endif
#endif

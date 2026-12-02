#if Timeline
    #if Metal && canImport(Metal) && canImport(AVFoundation)
        @_exported public import Motion_Encoding
        @_exported public import Motion_Reel
        @_exported public import Picture_Metal
    #endif
#endif

#if Encoding && canImport(AVFoundation)
    import Motion

    extension Motion.Encoding.Wait {
        enum Progress: Sendable {
            case moved
            case ended(Result<Void, Motion.Encoding.Error>)
        }
    }
#endif

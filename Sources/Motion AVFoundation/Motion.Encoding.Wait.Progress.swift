#if Encoding && canImport(AVFoundation)
    import Motion

    extension Motion.Encoding.Wait {
        /// What an export says while it runs: that it moved on, or how it ended.
        enum Progress: Sendable {
            case moved
            case ended(Result<Void, Motion.Encoding.Error>)
        }
    }
#endif

#if Picture
    import File_Cache
    import Motion

    extension Motion.Hosting.Picture.Frames.Recent {
        struct Waiting: Sendable {
            let run: Int
            let place: Int
            let position: Ordinal
            let key: File.Cache.Key?
        }
    }
#endif

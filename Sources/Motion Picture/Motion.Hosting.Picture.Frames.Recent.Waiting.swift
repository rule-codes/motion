#if Picture
    import File_Cache
    import Motion

    extension Motion.Hosting.Picture.Frames.Recent {
        /// A frame left with the frame that draws its picture: the run it belongs to, its place among that run's
        /// positions and its key.
        struct Waiting: Sendable {
            let run: Int
            let place: Int
            let key: File.Cache.Key?
        }
    }
#endif

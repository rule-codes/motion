#if Timeline
    import Motion
    import Picture

    extension Motion.Reel.Drawing {
        /// The drawings built, by the drawing each was built for.
        final class Built {
            var results:
                [ObjectIdentifier: (
                    drawing: Motion.Reel<Key>.Drawing, result: Result<@Sendable (Motion.Reel<Key>.Frame, Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture, Typesetting.Error>
                )] = [:]
        }
    }
#endif

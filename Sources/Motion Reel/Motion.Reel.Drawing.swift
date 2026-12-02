#if Timeline
    import Motion
    import Picture

    extension Motion.Reel {
        /// What draws a part's or a layer's frames, built by the first frame drawn and kept by whoever draws. A
        /// building that fails is not tried again: every frame drawn there fails as it did.
        final class Drawing: Sendable {
            let building: @Sendable () throws(Typesetting.Error) -> @Sendable (Frame, Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture

            init(_ building: @escaping @Sendable () throws(Typesetting.Error) -> @Sendable (Frame, Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture) {
                self.building = building
            }
        }
    }

    extension Motion.Reel.Drawing {
        /// The picture of a frame, the drawing built now where it is not kept.
        func picture(_ frame: Motion.Reel<Key>.Frame, keeping kept: Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture {
            try result(in: kept).get()(frame, kept)
        }

        /// Whether the drawing could not be built, building it now where it is not kept.
        func failed(in kept: Picture::Picture.Kept) -> Bool {
            if case .failure = result(in: kept) { true } else { false }
        }

        func result(in kept: Picture::Picture.Kept) -> Result<@Sendable (Motion.Reel<Key>.Frame, Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture, Typesetting.Error> {
            let built = kept.value(Built.self) { Built() }
            if let found = built.results[ObjectIdentifier(self)] { return found.result }
            let result = Result { () throws(Typesetting.Error) in try building() }
            built.results[ObjectIdentifier(self)] = (self, result)
            return result
        }
    }
#endif

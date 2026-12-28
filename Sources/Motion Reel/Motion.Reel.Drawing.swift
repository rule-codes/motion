#if Timeline
    import Motion
    import Picture

    extension Motion.Reel {
        final class Drawing: Sendable {
            let building: @Sendable () throws(Typesetting.Error) -> @Sendable (Frame, Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture

            init(_ building: @escaping @Sendable () throws(Typesetting.Error) -> @Sendable (Frame, Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture) {
                self.building = building
            }
        }
    }

    extension Motion.Reel.Drawing {
        func picture(_ frame: Motion.Reel<Key>.Frame, keeping kept: Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture {
            switch result(in: kept) {
            case .success(let picture): try picture(frame, kept)
            case .failure(let error): throw error
            }
        }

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

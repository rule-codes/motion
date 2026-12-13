#if Picture
    public import Motion
    import Picture

    extension Motion.Hosting.Picture.Frames {
        public actor Feed<Frame: Sendable> {
            let frames: Motion.Hosting.Picture.Frames
            let count: Cardinal
            let ahead: Cardinal
            let form: Motion.Hosting.Picture.Frames.Form<Frame>
            var first: Int = 0
            var held: [Frame] = []

            var coming: (first: Int, drawing: Task<Result<[Frame], Motion.Hosting.Picture.Frames.Error>, Never>)?

            let recent = Motion.Hosting.Picture.Frames.Recent()

            init(
                _ frames: Motion.Hosting.Picture.Frames,
                count: Cardinal,
                ahead: Cardinal,
                _ form: Motion.Hosting.Picture.Frames.Form<Frame>
            ) {
                self.frames = frames
                self.count = count
                self.ahead = ahead
                self.form = form
            }
        }
    }

    extension Motion.Hosting.Picture.Frames.Feed {
        public func frame(at position: Ordinal) async throws(Motion.Hosting.Picture.Frames.Error) -> Frame? {
            let place = Int(bitPattern: position)
            let end = Int(clamping: count)
            guard place < end else { return nil }
            if (first..<first + held.count).contains(place) { return held[place - first] }
            let drawn =
                if let drawing = claim(place) {
                    await drawing.value
                } else {
                    await Self.stretch(from: place, end, ahead, frames, form, recent)
                }
            let stretch = try drawn.get()
            keep(stretch, from: place, end)
            return stretch[0]
        }

        func claim(_ place: Int) -> Task<Result<[Frame], Motion.Hosting.Picture.Frames.Error>, Never>? {
            defer { coming = nil }
            if let coming, coming.first == place { return coming.drawing }
            coming?.drawing.cancel()
            return nil
        }

        func keep(_ stretch: [Frame], from place: Int, _ end: Int) {
            first = place
            held = stretch
            let next = place + stretch.count
            guard next < end, !stretch.isEmpty, coming?.first != next else { return }
            coming?.drawing.cancel()
            let (ahead, frames, form, recent) = (ahead, frames, form, recent)
            coming = (next, Task { await Self.stretch(from: next, end, ahead, frames, form, recent) })
        }

        @concurrent
        static func stretch(
            from place: Int,
            _ end: Int,
            _ ahead: Cardinal,
            _ frames: Motion.Hosting.Picture.Frames,
            _ form: Motion.Hosting.Picture.Frames.Form<Frame>,
            _ recent: Motion.Hosting.Picture.Frames.Recent
        ) async -> Result<[Frame], Motion.Hosting.Picture.Frames.Error> {
            let positions = (place..<Swift.min(place + Int(clamping: ahead), end)).map { Ordinal(UInt($0)) }
            do throws(Motion.Hosting.Picture.Frames.Error) {
                return .success(try await frames.drawn(positions, as: form, recent: recent))
            } catch {
                return .failure(error)
            }
        }
    }
#endif

#if Picture
    public import Motion
    import Picture

    extension Motion.Hosting.Picture.Frames {
        /// The first frames of a motion handed over one at a time, drawn a stretch ahead: asking for a frame it
        /// does not hold makes it draw that frame and the ones after it, as many as a stretch is long, side by
        /// side, and let go of the stretch before. As soon as it hands over a stretch it starts drawing the next,
        /// so that asking in order, as an encoder or a loop that writes numbered files does, finds the next stretch
        /// drawn or being drawn while it takes the frames of this one: every frame is drawn once, and at most two
        /// stretches are held.
        public actor Feed<Frame: Sendable> {
            let frames: Motion.Hosting.Picture.Frames
            let count: Cardinal
            let ahead: Cardinal
            let form: Motion.Hosting.Picture.Frames.Form<Frame>
            var first: Int = 0
            var held: [Frame] = []

            /// The stretch after the one held, from its first place, being drawn while the one held is taken.
            var coming: (first: Int, drawing: Task<Result<[Frame], Motion.Hosting.Picture.Frames.Error>, Never>)?

            /// The pictures drawn last, shared from one stretch to the next, so a still held across stretches is
            /// drawn once.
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
        /// The frame at a position, or nil from `count` on. A stretch that fails is thrown, and is tried again
        /// when it is next asked for. Each call answers from the stretch it drew itself, so callers that ask at once
        /// for places far apart each get their own frame (swift-motion#10).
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

        /// The stretch being drawn from a place, taken out of `coming`; or nil, with `coming` cancelled, when the
        /// stretch being drawn starts elsewhere.
        func claim(_ place: Int) -> Task<Result<[Frame], Motion.Hosting.Picture.Frames.Error>, Never>? {
            defer { coming = nil }
            if let coming, coming.first == place { return coming.drawing }
            coming?.drawing.cancel()
            return nil
        }

        /// Holds a stretch drawn from a place and starts drawing the one after it, in one step: another call may
        /// have held its own stretch or started another while this one waited, so the stretch being drawn is read
        /// here, and cancelled when it is replaced.
        func keep(_ stretch: [Frame], from place: Int, _ end: Int) {
            first = place
            held = stretch
            let next = place + stretch.count
            guard next < end, !stretch.isEmpty, coming?.first != next else { return }
            coming?.drawing.cancel()
            let (ahead, frames, form, recent) = (ahead, frames, form, recent)
            coming = (next, Task { await Self.stretch(from: next, end, ahead, frames, form, recent) })
        }

        /// The frames of the stretch from a place, drawn side by side, or why they could not be.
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

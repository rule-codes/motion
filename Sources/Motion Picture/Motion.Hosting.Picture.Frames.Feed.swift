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
            guard let place = Int(exactly: position) else { return nil }
            if let kept = kept(at: place) { return kept }
            let positions = positions(from: place)
            guard !positions.isEmpty else { return nil }
            let drawn =
                if let drawing = claim(place) {
                    await drawing.value
                } else {
                    await Self.stretch(positions, frames, form, recent)
                }
            switch drawn {
            case .success(let stretch): keep(stretch, from: place)
            case .failure(let error): throw error
            }
            return kept(at: place)
        }

        func kept(at place: Int) -> Frame? {
            let offset = place &- first
            guard offset >= 0, offset < held.count else { return nil }
            return held[offset]
        }

        func claim(_ place: Int) -> Task<Result<[Frame], Motion.Hosting.Picture.Frames.Error>, Never>? {
            defer { coming = nil }
            if let coming, coming.first == place { return coming.drawing }
            coming?.drawing.cancel()
            return nil
        }

        func keep(_ stretch: [Frame], from place: Int) {
            first = place
            held = stretch
            let next = place &+ stretch.count
            let positions = positions(from: next)
            guard !positions.isEmpty, coming?.first != next else { return }
            coming?.drawing.cancel()
            let (frames, form, recent) = (frames, form, recent)
            coming = (next, Task { await Self.stretch(positions, frames, form, recent) })
        }

        func positions(from place: Int) -> [Ordinal] {
            let (last, far) = place.addingReportingOverflow(Int(clamping: ahead))
            let end = Int(clamping: count)
            return stride(from: place, to: far ? end : Swift.min(last, end), by: 1).map { Ordinal($0.magnitude) }
        }

        @concurrent
        static func stretch(
            _ positions: [Ordinal],
            _ frames: Motion.Hosting.Picture.Frames,
            _ form: Motion.Hosting.Picture.Frames.Form<Frame>,
            _ recent: Motion.Hosting.Picture.Frames.Recent
        ) async -> Result<[Frame], Motion.Hosting.Picture.Frames.Error> {
            do throws(Motion.Hosting.Picture.Frames.Error) {
                return .success(try await frames.drawn(positions, as: form, recent: recent))
            } catch {
                return .failure(error)
            }
        }
    }
#endif

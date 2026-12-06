#if Encoding && canImport(AVFoundation)
    import AVFoundation
    public import Motion
    public import Path
    import Path_Foundation_Integration

    extension Motion {
        /// A movie file read back as frames: the picture shown at exact instants or frame positions, as rasters.
        ///
        /// An instant is a time in seconds from the movie's start, and the frame shown there is the last one whose
        /// presentation starts at or before it, with no tolerance either way. A frame position is shown at its
        /// center at the movie's rate. Frames are decoded by one `AVAssetReader` pass over the stretch asked for,
        /// from the sync frame before its start, and only the frames asked for become rasters.
        public struct Decoding: Sendable, Hashable {
            /// The movie read.
            public let path: Path

            /// The movie's codec, size, frames, length and rate, read from its file.
            public let inspection: Motion.Encoding.Inspection

            /// Reads the movie's inspection. A file that is no movie, or has no picture, fails with `.reader`.
            public init(_ path: Path) async throws(Motion.Encoding.Error) {
                self.path = path
                self.inspection = try await Motion.Encoding.Inspection(of: path)
            }
        }
    }

    extension Motion.Decoding {
        /// The movie's file URL, as AVFoundation takes it.
        var url: URL { URL(path) }
    }

    extension Motion.Decoding {
        /// The frames shown at these instants, in the order given: nil for an instant before zero or at or after the
        /// end of the movie's last frame.
        public func frames(at instants: [Rational]) async throws(Motion.Encoding.Error) -> [Raster<Pixel.BGRA>?] {
            let wanted = Array(Set(instants.filter { $0 >= .zero })).sorted()
            guard let first = wanted.first else { return instants.map { _ in nil } }
            let shown = try await Motion.Encoding.reading { () async throws(Motion.Encoding.Error) in try await decode(wanted, from: first) }
            return instants.map { shown[$0] }
        }

        /// The frame shown at an instant, or nil before zero and from the end of the movie's last frame on.
        public func frame(at instant: Rational) async throws(Motion.Encoding.Error) -> Raster<Pixel.BGRA>? {
            try await frames(at: [instant])[0]
        }

        /// The frames at these positions, in the order given, each the frame shown at its center at the movie's rate.
        /// A position at or beyond the movie's frames fails with `.frame` before anything is decoded, and a movie that
        /// states no rate with `.reader`.
        public func frames(positions: [Ordinal]) async throws(Motion.Encoding.Error) -> [Raster<Pixel.BGRA>] {
            guard let rate = inspection.rate else { throw .reader("\(url.lastPathComponent) states no frame duration") }
            if let beyond = positions.first(where: { $0 >= Ordinal(inspection.frames) }) { throw .frame(beyond) }
            let shown = try await frames(at: positions.map { rate.centre(of: Integer(Int(bitPattern: $0))) })
            return try zip(positions, shown).map { position, raster throws(Motion.Encoding.Error) in
                guard let raster else { throw .frame(position) }
                return raster
            }
        }

        /// The frame at a position: the frame shown at its center at the movie's rate.
        public func frame(position: Ordinal) async throws(Motion.Encoding.Error) -> Raster<Pixel.BGRA> {
            try await frames(positions: [position])[0]
        }

        /// The frames shown at instants given in ascending order, by instant, read in one pass from the sync frame
        /// before the first; a failure of AVFoundation's to read them fails with `.reader`.
        func decode(_ wanted: [Rational], from first: Rational) async throws(Motion.Encoding.Error) -> [Rational: Raster<Pixel.BGRA>] {
            let asset = AVURLAsset(url: url)
            let name = url.lastPathComponent
            let stop: @Sendable () -> Void = { asset.cancelLoading() }
            let (track, scale, limit) = try await Motion.Encoding.Wait.load("the picture of \(name)", stop: stop) { () async throws(Motion.Encoding.Error) in
                try await Motion.Encoding.framework(failing: Motion.Encoding.Error.reader) {
                    guard let track = try await asset.loadTracks(withMediaType: .video).first else {
                        throw Motion.Encoding.Error.reader("\(name) has no picture")
                    }
                    return (track, try await track.load(.naturalTimeScale), Motion.Encoding.instant(try await track.load(.timeRange).end))
                }
            }
            return try await Motion.Encoding.framework(failing: Motion.Encoding.Error.reader) {
                let reader = try AVAssetReader(asset: asset)
                let ticks = ((first * Rational(Integer(scale))).floor - Integer(scale)).exactly(CMTimeValue.self) ?? .max
                reader.timeRange = CMTimeRange(start: CMTime(value: Swift.max(ticks, 0), timescale: scale), duration: .positiveInfinity)
                let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
                let samples = Motion.Encoding.Wait.Held(reader.outputProvider(for: output))
                try reader.start()
                var shown: [Rational: Raster<Pixel.BGRA>] = [:]
                var next = wanted.startIndex
                var held: (start: Rational, end: Rational?, raster: Raster<Pixel.BGRA>?)?
                while next < wanted.endIndex {
                    guard let buffer = try await Motion.Encoding.Wait.sample("the next frame of \(name)", of: samples, failing: Motion.Encoding.Error.reader, stop: stop) else { break }
                    let timing = buffer.withUnsafeSampleBuffer { sample in (sample.presentationTimeStamp, sample.duration) }
                    guard let begins = Motion.Encoding.instant(timing.0) else { continue }
                    if let frame = held {
                        while next < wanted.endIndex, wanted[next] < begins {
                            if wanted[next] >= frame.start { shown[wanted[next]] = frame.raster }
                            next += 1
                        }
                    }
                    // WHY: a decoded frame may state no duration; the last one then lasts until the picture's end.
                    let ends = Motion.Encoding.instant(timing.1).flatMap { $0 > .zero ? begins + $0 : nil } ?? limit
                    // WHY: only a frame that can show at the next instant asked for becomes a raster.
                    let needed = next < wanted.endIndex && ends.map { wanted[next] < $0 } ?? true
                    held = (begins, ends, needed ? buffer.withUnsafeSampleBuffer { sample in sample.imageBuffer.flatMap(Motion.Encoding.raster) } : nil)
                }
                if let frame = held {
                    for instant in wanted[next...] where instant >= frame.start && frame.end.map({ instant < $0 }) ?? false {
                        shown[instant] = frame.raster
                    }
                }
                reader.cancelReading()
                return shown
            }
        }
    }
#endif

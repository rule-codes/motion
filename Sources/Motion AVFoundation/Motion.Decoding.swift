#if Encoding && canImport(AVFoundation)
    import AVFoundation
    public import Motion
    public import Path
    import Path_Foundation_Integration

    extension Motion {
        public struct Decoding: Sendable, Hashable {
            public let path: Path

            public let inspection: Motion.Encoding.Inspection

            public init(_ path: Path) async throws(Motion.Encoding.Error) {
                self.path = path
                self.inspection = try await Motion.Encoding.Inspection(of: path)
            }
        }
    }

    extension Motion.Decoding {
        var url: URL { URL(path) }
    }

    extension Motion.Decoding {
        public func frames(at instants: [Rational]) async throws(Motion.Encoding.Error) -> [Raster<Pixel.BGRA>?] {
            let wanted = Array(Set(instants.filter { $0 >= .zero })).sorted()
            guard let first = wanted.first else { return instants.map { _ in nil } }
            let shown = try await Motion.Encoding.reading { () async throws(Motion.Encoding.Error) in try await decode(wanted, from: first) }
            return instants.map { shown[$0] }
        }

        public func frame(at instant: Rational) async throws(Motion.Encoding.Error) -> Raster<Pixel.BGRA>? {
            try await frames(at: [instant])[0]
        }

        public func frames(positions: [Ordinal]) async throws(Motion.Encoding.Error) -> [Raster<Pixel.BGRA>] {
            guard let rate = inspection.rate else { throw .reader("\(url.lastPathComponent) states no frame duration") }
            if let beyond = positions.first(where: { $0 >= Ordinal(inspection.frames) }) { throw .frame(beyond) }
            let shown = try await frames(at: positions.map { rate.centre(of: Integer(Int(bitPattern: $0))) })
            return try zip(positions, shown).map { position, raster throws(Motion.Encoding.Error) in
                guard let raster else { throw .frame(position) }
                return raster
            }
        }

        public func frame(position: Ordinal) async throws(Motion.Encoding.Error) -> Raster<Pixel.BGRA> {
            try await frames(positions: [position])[0]
        }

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
                    let ends = Motion.Encoding.instant(timing.1).flatMap { $0 > .zero ? begins + $0 : nil } ?? limit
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

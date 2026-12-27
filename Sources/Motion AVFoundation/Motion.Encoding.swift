#if Encoding && canImport(AVFoundation)
    import AVFoundation
    import Thread
    public import ITU_T_H_273
    public import Motion
    public import Path
    import Path_Foundation_Integration
    import Signal

    #if FileSystem
        import File_System
    #endif

    extension Motion {
        public struct Encoding: Sendable, Hashable {
            public var format: Motion.Format
            public var signal: ITU.T.H.`273`.Signal
            public var bits: Cardinal

            public init(
                _ format: Motion.Format,
                signal: ITU.T.H.`273`.Signal = ITU.T.H.`273`.Signal.sRGB.carried(by: .bt709),
                bits: Cardinal? = nil
            ) {
                self.format = format
                self.signal = signal
                self.bits = bits ?? Self.bits(width: format.width, height: format.height)
            }
        }
    }

    extension Motion.Encoding {
        static func framework<T>(
            failing failure: (Swift.String) -> Motion.Encoding.Error,
            // swift-linter:disable:next untyped throws
            // REASON: AVFoundation's calls throw untyped; this is the one place their errors become typed.
            body: () async throws -> T
        ) async throws(Motion.Encoding.Error) -> T {
            do {
                return try await body()
            } catch let own as Motion.Encoding.Error {
                throw own
            } catch {
                throw failure("\(error)")
            }
        }
    }

    extension Motion.Encoding {
        static func reading<T, Failure: Swift.Error>(_ body: () async throws(Failure) -> T) async throws(Failure) -> T {
            try await withTaskExecutorPreference(Thread::Thread.Executor(), operation: body)
        }

        static func bits(width: Cardinal, height: Cardinal) -> Cardinal {
            guard let columns = Int(exactly: width), let rows = Int(exactly: height) else { return .max }
            let (pixels, wide) = columns.multipliedReportingOverflow(by: rows)
            let (bits, long) = pixels.multipliedReportingOverflow(by: 4)
            return wide || long ? .max : Cardinal(UInt(bits))
        }

        public static let side: Cardinal = 16

        func sizes() throws(Motion.Encoding.Error) -> (width: Int, height: Int, bits: Int) {
            guard format.width >= Self.side, format.height >= Self.side, let wide = Int(exactly: format.width), let tall = Int(exactly: format.height), let rate = Int(exactly: bits) else {
                throw .size(width: format.width, height: format.height, bits: bits)
            }
            return (wide, tall, rate)
        }

        var properties: [Swift.String: Swift.String]? {
            let primaries: Swift.String? =
                switch signal.primaries {
                case .bt709: AVVideoColorPrimaries_ITU_R_709_2
                case .bt2020: AVVideoColorPrimaries_ITU_R_2020
                case .displayP3: AVVideoColorPrimaries_P3_D65
                default: nil
                }
            let transfer: Swift.String? =
                switch signal.transfer {
                case .bt709, .bt601: AVVideoTransferFunction_ITU_R_709_2
                case .sRGB: AVVideoTransferFunction_IEC_sRGB
                case .pq: AVVideoTransferFunction_SMPTE_ST_2084_PQ
                case .hlg: AVVideoTransferFunction_ITU_R_2100_HLG
                case .linear: AVVideoTransferFunction_Linear
                default: nil
                }
            let matrix: Swift.String? =
                switch signal.matrix {
                case .bt709: AVVideoYCbCrMatrix_ITU_R_709_2
                case .bt601: AVVideoYCbCrMatrix_ITU_R_601_4
                case .bt2020: AVVideoYCbCrMatrix_ITU_R_2020
                default: nil
                }
            guard let primaries, let transfer, let matrix, signal.range == .limited else { return nil }
            return [AVVideoColorPrimariesKey: primaries, AVVideoTransferFunctionKey: transfer, AVVideoYCbCrMatrixKey: matrix]
        }

        public func write(frames count: Cardinal, to path: Path, raster: (Ordinal) async -> Raster<Pixel.BGRA>?) async throws(Motion.Encoding.Error) {
            try await write(count, frames: { position in await raster(position).map(Frame.raster) }, to: path)
        }

        public func write(_ count: Cardinal, frames frame: (Ordinal) async -> Frame?, to path: Path) async throws(Motion.Encoding.Error) {
            guard let properties else { throw .signal(signal) }
            _ = try sizes()
            _ = try end(of: count)
            try await Self.reading { () async throws(Error) in
                try await encode(frames: count, to: URL(path), properties: properties, frame: frame)
            }
        }

        func encode(frames count: Cardinal, to url: URL, properties: [Swift.String: Swift.String], frame: (Ordinal) async -> Frame?) async throws(Error) {
            try await Self.framework(failing: Error.writer) {
                let sizes = try sizes()
                let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
                writer.movieTimeScale = try timescale()
                let input = AVAssetWriterInput(
                    mediaType: .video,
                    outputSettings: [
                        AVVideoCodecKey: AVVideoCodecType.h264,
                        AVVideoWidthKey: sizes.width,
                        AVVideoHeightKey: sizes.height,
                        AVVideoColorPropertiesKey: properties,
                        AVVideoCompressionPropertiesKey: [
                            AVVideoAverageBitRateKey: sizes.bits,
                            AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                        ],
                    ]
                )
                input.mediaTimeScale = try timescale()
                let attributes = CVPixelBufferCreationAttributes(
                    pixelFormatType: CVPixelFormatType(rawValue: kCVPixelFormatType_32BGRA),
                    size: CVImageSize(width: sizes.width, height: sizes.height),
                    compatibility: [.cgBitmapContext, .cgImage]
                )
                let receiver = Wait.Held(writer.inputPixelBufferReceiver(for: input, pixelBufferAttributes: attributes))
                let name = url.lastPathComponent
                try writer.start()
                writer.startSession(atSourceTime: .zero)
                var index = Ordinal.zero
                while index < Ordinal(count) {
                    guard let made = await frame(index) else { throw Error.frame(index) }
                    let at = try time(of: index)
                    switch made {
                    case .raster(let raster):
                        guard raster.width == format.width, raster.height == format.height else { throw Error.frame(index) }
                        try await Wait.answer("the writer to take frame \(index) of \(name)", on: receiver.executor) { () async throws(Error) in
                            try await receiver.append(raster, at: at, attributes: attributes)
                        }

                    case .buffer(let buffer):
                        try await Wait.answer("the writer to take frame \(index) of \(name)", on: receiver.executor) { () async throws(Error) in
                            try await receiver.append(buffer, at: at)
                        }
                    }
                    index = index.successor.saturating()
                }
                await receiver.finish()
                writer.endSession(atSourceTime: try end(of: count))
                try await Self.finish(Wait.Held(writer), name)
            }
        }

        func timescale() throws(Motion.Encoding.Error) -> CMTimeScale {
            guard let scale = format.rate.frequency.numerator.exactly(CMTimeScale.self) else { throw .rate(format.rate) }
            return scale
        }

        func time(of index: Ordinal) throws(Motion.Encoding.Error) -> CMTime {
            try end(of: Cardinal(index))
        }

        func end(of count: Cardinal) throws(Motion.Encoding.Error) -> CMTime {
            let scale = try timescale()
            guard let frames = Int(exactly: count), let ticks = (Integer(frames) * format.rate.frequency.denominator).exactly(CMTimeValue.self) else { throw .length(count) }
            return CMTime(value: ticks, timescale: scale)
        }

        static func copy(_ raster: Raster<Pixel.BGRA>, into buffer: inout CVMutablePixelBuffer) {
            unsafe buffer.accessUnsafeMutableRawPlaneBytes { planes in
                guard let plane = unsafe planes.first else { return }
                guard let columns = Int(exactly: raster.width), let rows = Int(exactly: raster.height) else { return }
                let row = columns * 4
                let stride = unsafe plane.properties.bytesPerRow
                raster.pixels.withUnsafeBytes { source in
                    if stride == row {
                        unsafe UnsafeMutableRawBufferPointer(rebasing: plane.bytes[0..<source.count]).copyMemory(from: source)
                        return
                    }
                    for line in (0..<rows) {
                        let start = line * row
                        unsafe UnsafeMutableRawBufferPointer(rebasing: plane.bytes[(line * stride)..<(line * stride + row)])
                            .copyMemory(from: UnsafeRawBufferPointer(rebasing: source[start..<(start + row)]))
                    }
                }
            }
        }
    }

    extension Motion.Encoding {
        public static func mux(_ silent: Path, _ sound: Path, to path: Path) async throws(Motion.Encoding.Error) {
            try await reading { () async throws(Error) in try await join(URL(silent), URL(sound), to: URL(path)) }
        }

        static func join(_ silent: URL, _ sound: URL, to url: URL) async throws(Error) {
            let picture = AVURLAsset(url: silent)
            let audio = AVURLAsset(url: sound)
            let names = "\(silent.lastPathComponent) and \(sound.lastPathComponent)"
            let loaded = try await Wait.load(
                "the tracks of \(names)",
                stop: {
                    picture.cancelLoading()
                    audio.cancelLoading()
                },
                loading: { () async throws(Error) in
                    try await framework(failing: Error.writer) {
                        let frames = try await picture.loadTracks(withMediaType: .video).first
                        return (
                            duration: try await picture.load(.duration),
                            frames: frames,
                            scale: try await frames?.load(.naturalTimeScale),
                            samples: try await audio.loadTracks(withMediaType: .audio).first,
                            heard: try await audio.load(.duration)
                        )
                    }
                }
            )
            let (duration, heard) = (loaded.duration, loaded.heard)
            let composition = AVMutableComposition()
            guard
                let frames = loaded.frames,
                let scale = loaded.scale,
                let samples = loaded.samples,
                let video = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
                let sound = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
            else { throw Error.writer("\(silent.lastPathComponent) or \(sound.lastPathComponent) has no track") }
            video.naturalTimeScale = scale
            try await framework(failing: Error.writer) {
                try video.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: frames, at: .zero)
                let length = min(duration, heard)
                try sound.insertTimeRange(CMTimeRange(start: .zero, duration: length), of: samples, at: .zero)
            }
            guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough) else {
                throw Error.writer("no passthrough export session")
            }
            session.shouldOptimizeForNetworkUse = true
            try await Wait.export("the joining of \(names)", of: session, to: url)
        }
    }

    extension Motion.Encoding {
        @discardableResult
        public static func read(_ path: Path, each: (Ordinal, Raster<Pixel.BGRA>) async -> Void) async throws(Motion.Encoding.Error) -> Cardinal {
            try await reading { () async throws(Error) -> Cardinal in try await decoded(URL(path), each: each) }
        }

        static func decoded(_ url: URL, each: (Ordinal, Raster<Pixel.BGRA>) async -> Void) async throws(Error) -> Cardinal {
            let asset = AVURLAsset(url: url)
            let name = url.lastPathComponent
            let stop: @Sendable () -> Void = { asset.cancelLoading() }
            let track = try await Wait.load("the picture of \(name)", stop: stop) { () async throws(Error) in
                try await framework(failing: Error.reader) {
                    guard let track = try await asset.loadTracks(withMediaType: .video).first else {
                        throw Error.reader("\(name) has no picture")
                    }
                    return track
                }
            }
            return try await framework(failing: Error.reader) {
                let reader = try AVAssetReader(asset: asset)
                let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as Swift.String: kCVPixelFormatType_32BGRA])
                let samples = Motion.Encoding.Wait.Held(reader.outputProvider(for: output))
                try reader.start()
                var frame = Ordinal.zero
                while true {
                    guard let buffer = try await Wait.sample("the next frame of \(name)", of: samples, failing: Error.reader, stop: stop) else { break }
                    guard let raster = buffer.withUnsafeSampleBuffer({ sample in sample.imageBuffer.flatMap(Self.raster) }) else { continue }
                    await each(frame, raster)
                    frame = frame.successor.saturating()
                }
                guard reader.status == .completed else { throw Error.reader(reader.error?.localizedDescription ?? "not read to the end") }
                return Cardinal(frame)
            }
        }

        static func raster(_ buffer: CVPixelBuffer) -> Raster<Pixel.BGRA>? {
            CVPixelBufferLockBaseAddress(buffer, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
            guard let base = unsafe CVPixelBufferGetBaseAddress(buffer),
                let width = UInt(exactly: CVPixelBufferGetWidth(buffer)),
                let height = UInt(exactly: CVPixelBufferGetHeight(buffer)),
                let stride = UInt(exactly: CVPixelBufferGetBytesPerRow(buffer))
            else { return nil }
            let memory = unsafe UnsafeRawBufferPointer(start: base, count: CVPixelBufferGetBytesPerRow(buffer) * CVPixelBufferGetHeight(buffer))
            do throws(Pixel.BGRA.Error) {
                return try Raster<Pixel.BGRA>(width: Cardinal(width), height: Cardinal(height), stride: Cardinal(stride), bytes: unsafe .init(_unsafeBytes: memory))
            } catch {
                return nil
            }
        }
    }

    extension Motion.Encoding {
        static func instant(_ time: CMTime) -> Rational? {
            guard time.isNumeric, time.timescale > 0 else { return nil }
            do throws(Rational.Error) {
                return try Rational(numerator: Integer(time.value), denominator: Integer(time.timescale))
            } catch {
                return nil
            }
        }

        static func time(_ instant: Rational) throws(Motion.Encoding.Error) -> CMTime {
            guard let value = instant.numerator.exactly(CMTimeValue.self), let scale = instant.denominator.exactly(CMTimeScale.self) else {
                throw .instant(instant)
            }
            return CMTime(value: value, timescale: scale)
        }
    }

    extension Motion.Encoding {
        public static func score(_ picture: Path, with cues: [Cue], to path: Path) async throws(Motion.Encoding.Error) {
            try await reading { () async throws(Error) in try await lay(cues, under: URL(picture), to: URL(path)) }
        }

        static func lay(_ cues: [Cue], under picture: URL, to url: URL) async throws(Error) {
            let movie = AVURLAsset(url: picture)
            let name = picture.lastPathComponent
            let (frames, format, range, scale) = try await Wait.load(
                "the picture of \(name)",
                stop: { movie.cancelLoading() },
                loading: { () async throws(Error) in
                    try await framework(failing: Error.writer) {
                        guard let frames = try await movie.loadTracks(withMediaType: .video).first, let format = try await frames.load(.formatDescriptions).first else {
                            throw Error.reader("\(name) has no picture")
                        }
                        return (frames, format, try await frames.load(.timeRange), try await frames.load(.naturalTimeScale))
                    }
                }
            )
            guard let film = instant(range.end) else { throw Error.reader("\(name) states no length") }
            let composition = AVMutableComposition()
            guard let video = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
                throw Error.writer("no picture track could be made")
            }
            video.naturalTimeScale = scale
            try await framework(failing: Error.writer) { try video.insertTimeRange(CMTimeRange(start: .zero, duration: range.end), of: frames, at: .zero) }
            var parameters: [AVMutableAudioMixInputParameters] = []
            var sounds: [AVURLAsset] = []
            for (index, cue) in cues.enumerated() {
                let (sound, samples, length) = try await stretch(of: cue, at: index, under: film, failing: Error.writer)
                sounds.append(sound)
                guard let track = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
                    throw Error.cue(Ordinal(UInt(index)))
                }
                let (start, duration, at) = (try time(cue.offset), try time(length), try time(cue.entry))
                try await framework(failing: Error.writer) { try track.insertTimeRange(CMTimeRange(start: start, duration: duration), of: samples, at: at) }
                parameters.append(try levels(of: cue, lasting: length, on: track))
            }
            guard !parameters.isEmpty else { throw Error.cue(.zero) }
            let mix = AVMutableAudioMix()
            mix.inputParameters = parameters
            try await framework(failing: Error.writer) {
                let reader = try AVAssetReader(asset: composition)
                let pictures = AVAssetReaderTrackOutput(track: video, outputSettings: nil)
                let mixed = AVAssetReaderAudioMixOutput(audioTracks: composition.tracks(withMediaType: .audio), audioSettings: Self.mixed)
                mixed.audioMix = mix
                let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
                writer.movieTimeScale = scale
                let copied = AVAssetWriterInput(mediaType: .video, outputSettings: nil, sourceFormatHint: format)
                copied.mediaTimeScale = scale
                let encoded = AVAssetWriterInput(mediaType: .audio, outputSettings: Self.aac)
                let (pictureProvider, soundProvider) = (reader.outputProvider(for: pictures), reader.outputProvider(for: mixed))
                let (pictureReceiver, soundReceiver) = (writer.inputReceiver(for: copied), writer.inputReceiver(for: encoded))
                let stop: @Sendable () -> Void = { [sounds] in
                    movie.cancelLoading()
                    for element in sounds { element.cancelLoading() }
                }
                try reader.start()
                try writer.start()
                writer.startSession(atSourceTime: .zero)
                async let picturesCopied: Void = pump(pictureProvider, into: pictureReceiver, of: "the picture of \(name)", stop: stop)
                async let soundsEncoded: Void = pump(soundProvider, into: soundReceiver, of: "the sound under \(name)", stop: stop)
                _ = try await (picturesCopied, soundsEncoded)
                writer.endSession(atSourceTime: range.end)
                try await Self.finish(Wait.Held(writer), url.lastPathComponent)
            }
        }

        static func stretch(of cue: Cue, at index: Int, under film: Rational, failing failure: (Swift.String) -> Motion.Encoding.Error) async throws(Error) -> (AVURLAsset, AVAssetTrack, Rational) {
            let file = URL(cue.sound)
            let sound = AVURLAsset(url: file)
            let loaded = try await Wait.load(
                "the sound of cue \(index), \(file.lastPathComponent)",
                stop: { sound.cancelLoading() },
                loading: { () async throws(Error) in
                    try await framework(failing: failure) {
                        (samples: try await sound.loadTracks(withMediaType: .audio).first, heard: instant(try await sound.load(.duration)))
                    }
                }
            )
            guard let samples = loaded.samples, let heard = loaded.heard else { throw Error.cue(Ordinal(UInt(index))) }
            let length = Swift.min(heard - cue.offset, film - cue.entry)
            guard cue.offset >= .zero, cue.entry >= .zero, length > .zero else { throw Error.cue(Ordinal(UInt(index))) }
            return (sound, samples, length)
        }

        static func levels(of cue: Cue, lasting length: Rational, on track: AVCompositionTrack) throws(Motion.Encoding.Error) -> AVMutableAudioMixInputParameters {
            let half = length * .half
            let long = cue.rise + cue.fall > length
            let rise = long ? Swift.min(cue.rise, half) : Swift.max(cue.rise, .zero)
            let fall = long ? Swift.min(cue.fall, half) : Swift.max(cue.fall, .zero)
            let levels = AVMutableAudioMixInputParameters(track: track)
            levels.setVolume(rise > .zero ? 0 : cue.gain.value, at: .zero)
            if rise > .zero {
                levels.setVolumeRamp(fromStartVolume: 0, toEndVolume: cue.gain.value, timeRange: CMTimeRange(start: try time(cue.entry), duration: try time(rise)))
            }
            if fall > .zero {
                levels.setVolumeRamp(fromStartVolume: cue.gain.value, toEndVolume: 0, timeRange: CMTimeRange(start: try time(cue.entry + length - fall), duration: try time(fall)))
            }
            return levels
        }

        static func pump(
            _ provider: sending Samples,
            into receiver: sending AVAssetWriterInput.SampleBufferReceiver,
            of what: Swift.String,
            stop: @escaping @Sendable () -> Void
        ) async throws(Motion.Encoding.Error) {
            let (samples, taking) = (Wait.Held(provider), Wait.Held(receiver))
            while true {
                guard let buffer = try await Wait.sample("the next sample of \(what)", of: samples, failing: Error.writer, stop: stop) else { break }
                try await Wait.answer("the writer to take a sample of \(what)", on: taking.executor) { () async throws(Error) in
                    try await taking.append(buffer)
                }
            }
            await taking.finish()
        }

        static func finish(_ writer: Wait.Held<AVAssetWriter>, _ name: Swift.String) async throws(Error) {
            let failure = try await Wait.answer("the writer to finish \(name)", on: writer.executor) { () async throws(Error) in
                await writer.finish()
            }
            if let failure { throw Error.writer(failure) }
        }

        typealias Samples = AVAssetReaderOutput.Provider<CMReadySampleBuffer<CMSampleBuffer.DynamicContent>>

        static var mixed: [Swift.String: Int] {
            [
                AVFormatIDKey: Int(kAudioFormatLinearPCM),
                AVSampleRateKey: 48_000,
                AVNumberOfChannelsKey: 2,
                AVLinearPCMBitDepthKey: 32,
                AVLinearPCMIsFloatKey: 1,
                AVLinearPCMIsBigEndianKey: 0,
                AVLinearPCMIsNonInterleaved: 0,
            ]
        }

        static var aac: [Swift.String: Int] {
            [AVFormatIDKey: Int(kAudioFormatMPEG4AAC), AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192_000]
        }
    }

    extension Motion.Encoding {
        public static func reduced(_ movie: Path, to path: Path, as preset: Preset) async throws(Motion.Encoding.Error) {
            let source = try await Inspection(of: movie)
            guard source.sounds <= 1 else { throw .sounds(source.sounds) }
            let size = preset.fit(width: source.width, height: source.height)
            try await reduced(URL(movie), to: URL(path), width: size.width, height: size.height, bits: bits(width: size.width, height: size.height))
        }

        static func reduced(_ movie: URL, to url: URL, width: Cardinal, height: Cardinal, bits: Cardinal) async throws(Motion.Encoding.Error) {
            guard width >= side, height >= side, let wide = Int(exactly: width), let tall = Int(exactly: height), let rate = Int(exactly: bits) else {
                throw .size(width: width, height: height, bits: bits)
            }
            try await reading { () async throws(Error) in try await shrink(movie, to: url, width: wide, height: tall, bits: rate) }
        }

        static func shrink(_ movie: URL, to url: URL, width: Int, height: Int, bits: Int) async throws(Error) {
            let asset = AVURLAsset(url: movie)
            let name = movie.lastPathComponent
            let stop: @Sendable () -> Void = { asset.cancelLoading() }
            let (frames, format, sounds, range, scale, hint) = try await Wait.load("the picture and sound of \(name)", stop: stop) { () async throws(Error) in
                try await framework(failing: Error.writer) {
                    guard let frames = try await asset.loadTracks(withMediaType: .video).first, let format = try await frames.load(.formatDescriptions).first else {
                        throw Error.reader("\(name) has no picture")
                    }
                    let sounds = try await asset.loadTracks(withMediaType: .audio)
                    guard sounds.count <= 1 else { throw Error.sounds(Cardinal(UInt(sounds.count))) }
                    let hint = try await sounds.first?.load(.formatDescriptions).first
                    return (frames, format, sounds, try await frames.load(.timeRange), try await frames.load(.naturalTimeScale), hint)
                }
            }
            try await framework(failing: Error.writer) {
                let reader = try AVAssetReader(asset: asset)
                let decoded = AVAssetReaderTrackOutput(track: frames, outputSettings: [kCVPixelBufferPixelFormatTypeKey as Swift.String: kCVPixelFormatType_32BGRA])
                let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
                writer.movieTimeScale = scale
                var settings: [Swift.String: Any] = [
                    AVVideoCodecKey: AVVideoCodecType.h264,
                    AVVideoWidthKey: width,
                    AVVideoHeightKey: height,
                    AVVideoScalingModeKey: AVVideoScalingModeResize,
                    AVVideoCompressionPropertiesKey: [
                        AVVideoAverageBitRateKey: bits,
                        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                    ],
                ]
                if let signal = Inspection.signal(format), let properties = Motion.Encoding(Motion.Format(width: .zero, height: .zero), signal: signal).properties {
                    settings[AVVideoColorPropertiesKey] = properties
                }
                let encoded = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
                encoded.mediaTimeScale = scale
                if let sound = sounds.first {
                    let copied = AVAssetReaderTrackOutput(track: sound, outputSettings: nil)
                    let copy = AVAssetWriterInput(mediaType: .audio, outputSettings: nil, sourceFormatHint: hint)
                    let (pictureProvider, pictureReceiver) = (reader.outputProvider(for: decoded), writer.inputReceiver(for: encoded))
                    let (soundProvider, soundReceiver) = (reader.outputProvider(for: copied), writer.inputReceiver(for: copy))
                    try reader.start()
                    try writer.start()
                    writer.startSession(atSourceTime: range.start)
                    async let picturesEncoded: Void = pump(pictureProvider, into: pictureReceiver, of: "the picture of \(name)", stop: stop)
                    async let soundCopied: Void = pump(soundProvider, into: soundReceiver, of: "the sound of \(name)", stop: stop)
                    _ = try await (picturesEncoded, soundCopied)
                } else {
                    let (pictureProvider, pictureReceiver) = (reader.outputProvider(for: decoded), writer.inputReceiver(for: encoded))
                    try reader.start()
                    try writer.start()
                    writer.startSession(atSourceTime: range.start)
                    try await pump(pictureProvider, into: pictureReceiver, of: "the picture of \(name)", stop: stop)
                }
                writer.endSession(atSourceTime: range.end)
                try await Self.finish(Wait.Held(writer), url.lastPathComponent)
            }
        }
    }

    extension Motion.Encoding {
        static func ladder(width: Cardinal, height: Cardinal) -> [(width: Cardinal, height: Cardinal)] {
            let wide = Int(clamping: width)
            let tall = Int(clamping: height)
            let floor = Int(clamping: side)
            var sizes: [(Int, Int)] = []
            var (numerator, denominator) = (1, 1)
            while true {
                let size = (even(wide * numerator / denominator), even(tall * numerator / denominator))
                guard Swift.min(size.0, size.1) >= floor, numerator < Int.max / 3, denominator < Int.max / 4 else { break }
                if sizes.last.map({ $0 != size }) ?? true { sizes.append(size) }
                (numerator, denominator) = (numerator * 3, denominator * 4)
            }
            let smallest = wide <= tall ? (floor, Swift.max(floor, even(tall * floor / Swift.max(wide, 1)))) : (Swift.max(floor, even(wide * floor / Swift.max(tall, 1))), floor)
            if sizes.last.map({ $0 != smallest }) ?? true { sizes.append(smallest) }
            return sizes.map { (Cardinal(UInt($0.0)), Cardinal(UInt($0.1))) }
        }

        static func even(_ pixels: Int) -> Int { pixels - pixels % 2 }

        static func allowance(frames: Cardinal) -> Int { 2048 + 16 * Int(clamping: frames) }

        static func soundBytes(of url: URL) async throws(Motion.Encoding.Error) -> Cardinal {
            let asset = AVURLAsset(url: url)
            let total = try await reading { () async throws(Error) -> Int64 in
                try await Wait.load(
                    "the sound of \(url.lastPathComponent)",
                    stop: { asset.cancelLoading() },
                    loading: { () async throws(Error) in
                        try await framework(failing: Error.reader) {
                            var total: Int64 = 0
                            for track in try await asset.loadTracks(withMediaType: .audio) {
                                total += try await track.load(.totalSampleDataLength)
                            }
                            return total
                        }
                    }
                )
            }
            return Cardinal(UInt(Swift.max(total, 0)))
        }
    }

    #if FileSystem
        extension Motion.Encoding {
            public static func reduced(_ movie: Path, to path: Path, within limit: Cardinal) async throws(Motion.Encoding.Error) {
                let url = URL(path)
                guard !File(path).stat.exists else { throw .writer("a file is already at \(url.lastPathComponent)") }
                let source = try await Inspection(of: movie)
                guard source.sounds <= 1 else { throw .sounds(source.sounds) }
                let length = try bytes(of: movie)
                guard length > limit else {
                    do throws(File.System.Copy.Error) {
                        try File(movie).copy.to(path)
                    } catch {
                        throw .writer("\(URL(movie).lastPathComponent) could not be copied to \(url.lastPathComponent): \(error)")
                    }
                    return
                }
                let sound = try await soundBytes(of: URL(movie))
                let room = Int(clamping: limit) - Int(clamping: sound) - Self.allowance(frames: source.frames)
                let seconds = Swift.max(source.duration.approximation, 1e-9)
                let sizes = ladder(width: source.width, height: source.height)
                var fewest: Cardinal?
                for (rung, size) in sizes.enumerated() {
                    let last = rung == sizes.indices.last
                    let most = Int(clamping: bits(width: size.width, height: size.height))
                    let least = Swift.max(most / 8, 1)
                    var rate = Swift.min(most, Int(Double(Swift.max(room, 0)) * 8 / seconds))
                    if rate < least {
                        guard last else { continue }
                        rate = least
                    }
                    for again in 0..<3 {
                        let attempt = try beside(url, ".\(url.lastPathComponent).\(getpid()).\(rung).\(again).mp4")
                        defer { remove(attempt) }
                        try await reduced(URL(movie), to: URL(attempt), width: size.width, height: size.height, bits: Cardinal(UInt(rate)))
                        let written = try bytes(of: attempt)
                        fewest = Swift.min(fewest ?? written, written)
                        if written <= limit {
                            do throws(File.System.Move.Error) {
                                try File(attempt).move.to(path)
                            } catch {
                                throw .writer("\(URL(attempt).lastPathComponent) could not become \(url.lastPathComponent): \(error)")
                            }
                            return
                        }
                        let picture = Swift.max(Double(Int(clamping: written) - Int(clamping: sound)), 1)
                        let allowed = Double(Int(clamping: limit) - Int(clamping: sound))
                        rate = Int(Double(rate) * allowed / picture * 0.9)
                        guard rate >= least else { break }
                    }
                }
                throw .limit(limit, fewest: fewest ?? length)
            }

            public func write(
                frames count: Cardinal,
                with cues: [Cue],
                to path: Path,
                raster: (Ordinal) async -> Raster<Pixel.BGRA>?
            ) async throws(Motion.Encoding.Error) {
                try await write(count, frames: { position in await raster(position).map(Frame.raster) }, with: cues, to: path)
            }

            public func write(
                _ count: Cardinal,
                frames frame: (Ordinal) async -> Frame?,
                with cues: [Cue],
                to path: Path
            ) async throws(Motion.Encoding.Error) {
                guard !cues.isEmpty else { return try await write(count, frames: frame, to: path) }
                let url = URL(path)
                guard !File(path).stat.exists else { throw .writer("a file is already at \(url.lastPathComponent)") }
                guard let film = Self.instant(try end(of: count)) else { throw .length(count) }
                try await Self.reading { () async throws(Error) in
                    for (index, cue) in cues.enumerated() { _ = try await Self.stretch(of: cue, at: index, under: film, failing: Error.reader) }
                }
                let picture = try Self.beside(url, ".\(url.lastPathComponent).\(getpid()).picture.mp4")
                Self.remove(picture)
                do throws(Motion.Encoding.Error) {
                    try await write(count, frames: frame, to: picture)
                } catch {
                    Self.remove(picture)
                    throw error
                }
                do throws(Motion.Encoding.Error) {
                    try await Self.score(picture, with: cues, to: path)
                } catch {
                    Self.remove(path)
                    throw .scored(error, picture: picture)
                }
                Self.remove(picture)
            }

            static func beside(_ url: URL, _ name: Swift.String) throws(Motion.Encoding.Error) -> Path {
                do throws(Path.Error) {
                    return try Path(url.deletingLastPathComponent().appending(path: name))
                } catch {
                    throw .writer("\(name) is no path: \(error)")
                }
            }

            static func remove(_ path: Path) {
                do throws(File.System.Delete.Error) {
                    try File(path).delete.existing()
                } catch {}
            }

            static func bytes(of path: Path) throws(Motion.Encoding.Error) -> Cardinal {
                let size: Kernel.File.Size
                do throws(Kernel.File.Stats.Error) {
                    size = try File(path).stat.size
                } catch {
                    throw .reader("\(URL(path).lastPathComponent) cannot be measured: \(error)")
                }
                guard let bytes = UInt(exactly: size.underlying) else { throw .reader("\(URL(path).lastPathComponent) cannot be measured") }
                return Cardinal(bytes)
            }
        }
    #endif
#endif

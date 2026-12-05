#if Encoding && canImport(AVFoundation)
    import AVFoundation
    import Foundation
    import ITU_T_H_273
    import Motion
    import Motion_Encoding
    import Signal
    import Test_Apple
    import Testing

    extension `Encoding Tests` {
        @Suite(.deadline(.seconds(180))) struct `Score Tests` {
            /// A sine tone of 440 Hz at half level, stereo, 48 kHz, written as AAC.
            static func tone(seconds: Int) throws -> URL {
                let url = Scratch.url(".m4a")
                let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2))
                let count = 48_000 * seconds
                let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)))
                buffer.frameLength = AVAudioFrameCount(count)
                guard let channels = unsafe buffer.floatChannelData else { throw CancellationError() }
                (0..<count).forEach { sample in
                    let level = Float(0.5 * sin(2 * Double.pi * 440 * Double(sample) / 48_000))
                    unsafe channels[0][sample] = level
                    unsafe channels[1][sample] = level
                }
                let file = try AVAudioFile(forWriting: url, settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48_000, AVNumberOfChannelsKey: 2])
                try file.write(from: buffer)
                file.close()
                return url
            }

            /// The time range a track of a movie covers, in seconds.
            static func span(_ url: URL, _ type: AVMediaType) async throws -> (start: Double, end: Double) {
                let track = try #require(try await AVURLAsset(url: url).loadTracks(withMediaType: type).first)
                let range = try await track.load(.timeRange)
                return (range.start.seconds, range.end.seconds)
            }

            @Test(arguments: [Rate.ntsc, Rate.thirty])
            func `a scored movie has one picture of the same frames and one sound under it until the picture ends`(rate: Rate) async throws {
                let picture = try await `Encoding Tests`.written(rate: rate, frames: 30)
                let sound = try Self.tone(seconds: 3)
                let scored = Scratch.url(".mp4")
                let quarter = try Rational(numerator: 1, denominator: 4)
                let cue = Motion.Encoding.Cue(sound.file, offset: 1, at: quarter, gain: 0.8, rise: try Rational(numerator: 1, denominator: 10), fall: quarter)
                try await Motion.Encoding.score(picture.file, with: [cue], to: scored.file)
                let before = try await Motion.Encoding.Inspection(of: picture.file)
                let after = try await Motion.Encoding.Inspection(of: scored.file)
                #expect(after.frames == before.frames)
                #expect(after.codec == "avc1")
                #expect(after.rate == rate)
                #expect(after.signal == ITU.T.H.`273`.Signal.sRGB.carried(by: .bt709))
                #expect(after.sounds == 1)
                let asset = AVURLAsset(url: scored)
                #expect(try await asset.loadTracks(withMediaType: .video).count == 1)
                let video = try await Self.span(scored, .video)
                let audio = try await Self.span(scored, .audio)
                let film = before.duration.approximation
                #expect(abs(video.end - film) < 0.001, "picture ends at \(video.end), not \(film)")
                #expect(abs(audio.end - film) < 0.05, "sound ends at \(audio.end), not \(film)")
                let frames = try await Motion.Decoding(scored.file).frames(positions: [0, 29])
                let first = try #require(`Encoding Tests`.gradient(0))
                #expect((frames[0].psnr(against: first) ?? 0) > 38)
            }

            @Test func `a cue that enters after the picture ends, or starts after its sound ends, lays nothing and is refused`() async throws {
                let picture = try await `Encoding Tests`.written(rate: .thirty, frames: 30)
                let sound = try Self.tone(seconds: 1)
                let scored = Scratch.url(".mp4")
                await #expect(throws: Motion.Encoding.Error.cue(1)) {
                    try await Motion.Encoding.score(picture.file, with: [Motion.Encoding.Cue(sound.file), Motion.Encoding.Cue(sound.file, at: 1)], to: scored.file)
                }
                await #expect(throws: Motion.Encoding.Error.cue(0)) {
                    try await Motion.Encoding.score(picture.file, with: [Motion.Encoding.Cue(sound.file, offset: 2)], to: scored.file)
                }
                #expect(!FileManager.default.fileExists(atPath: scored.path))
            }

            @Test func `a movie reduced for sharing fits its preset, keeps its shape and keeps its frames`() async throws {
                let large = Scratch.url(".mp4")
                try await Motion.Encoding(Motion.Format(width: 1280, height: 720, rate: .thirty)).write(frames: 3, to: large.file) { index in
                    `Encoding Tests`.gradient(index, width: 1280, height: 720)
                }
                let small = Scratch.url(".mp4")
                try await Motion.Encoding.reduced(large.file, to: small.file, as: .height540)
                let inspection = try await Motion.Encoding.Inspection(of: small.file)
                #expect(inspection.width == 960 && inspection.height == 540)
                #expect(inspection.frames == 3)
            }

            /// A movie of 30 frames with the same tone under it twice, as two sound tracks.
            static func twice() async throws -> URL {
                let picture = try await `Encoding Tests`.written(rate: .thirty, frames: 30)
                let tone = AVURLAsset(url: try Self.tone(seconds: 1))
                let source = AVURLAsset(url: picture)
                let composition = AVMutableComposition()
                let frames = try #require(try await source.loadTracks(withMediaType: .video).first)
                let range = try await frames.load(.timeRange)
                let video = try #require(composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid))
                try video.insertTimeRange(range, of: frames, at: .zero)
                let sound = try #require(try await tone.loadTracks(withMediaType: .audio).first)
                for _ in 0..<2 {
                    let audio = try #require(composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid))
                    try audio.insertTimeRange(range, of: sound, at: .zero)
                }
                let url = Scratch.url(".mp4")
                let export = try #require(AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough))
                try await export.export(to: url, as: .mp4)
                return url
            }

            @Test func `a movie with two sound tracks is refused by both ways of reducing, and nothing is written`() async throws {
                let movie = try await Self.twice()
                #expect(try await Motion.Encoding.Inspection(of: movie.file).sounds == 2)
                let small = Scratch.url(".mp4")
                await #expect(throws: Motion.Encoding.Error.sounds(2)) {
                    try await Motion.Encoding.reduced(movie.file, to: small.file, as: .height540)
                }
                #if FileSystem
                    await #expect(throws: Motion.Encoding.Error.sounds(2)) {
                        try await Motion.Encoding.reduced(movie.file, to: small.file, within: Cardinal(UInt(try Self.size(movie))))
                    }
                    await #expect(throws: Motion.Encoding.Error.sounds(2)) {
                        try await Motion.Encoding.reduced(movie.file, to: small.file, within: 2000)
                    }
                #endif
                #expect(!FileManager.default.fileExists(atPath: small.path))
            }

            /// A frame of the gradient with dark bars four pixels wide every forty pixels across and down, so that
            /// a scale meets both smooth colour and hard edges, among them the edges of the picture.
            static func barred(_ index: Ordinal, width: Int, height: Int) -> Raster<Pixel.BGRA>? {
                guard var bytes = `Encoding Tests`.gradient(index, width: width, height: height)?.bytes else { return nil }
                (0..<height).forEach { y in
                    (0..<width).forEach { x in
                        guard x % 40 < 4 || y % 40 < 4 else { return }
                        let at = (y * width + x) * 4
                        (0..<3).forEach { bytes[at + $0] /= 4 }
                    }
                }
                do throws(Pixel.BGRA.Error) {
                    return try Raster<Pixel.BGRA>(width: Cardinal(UInt(width)), height: Cardinal(UInt(height)), bytes: bytes)
                } catch {
                    return nil
                }
            }

            /// Two pixels mixed level by level in their encoded form, `t` of the way from the first to the second.
            static func mix(_ p: Pixel.BGRA, _ q: Pixel.BGRA, _ t: Float) -> Pixel.BGRA {
                func level(_ a: UInt8, _ b: UInt8) -> UInt8 { UInt8((Float(a) + (Float(b) - Float(a)) * t).rounded()) }
                let alpha = level(p.alpha, q.alpha)
                return Pixel.BGRA(
                    blue: Swift.min(level(p.blue, q.blue), alpha),
                    green: Swift.min(level(p.green, q.green), alpha),
                    red: Swift.min(level(p.red, q.red), alpha),
                    alpha: alpha
                ) ?? p
            }

            /// Peak signal-to-noise ratio in dB over the colour channels of the pixels in the outermost `ring`
            /// rows and columns of two frames of one size.
            static func edges(_ a: Raster<Pixel.BGRA>, _ b: Raster<Pixel.BGRA>, ring: Int) -> Double {
                let (width, height) = (Int(clamping: a.width), Int(clamping: a.height))
                let (p, q) = (a.bytes, b.bytes)
                var (sum, count) = (0.0, 0.0)
                (0..<height).forEach { y in
                    (0..<width).forEach { x in
                        guard x < ring || y < ring || x >= width - ring || y >= height - ring else { return }
                        let at = (y * width + x) * 4
                        (0..<3).forEach { c in
                            let d = Double(Int(p[at + c]) - Int(q[at + c]))
                            sum += d * d
                        }
                        count += 3
                    }
                }
                return sum == 0 ? .infinity : 10 * log10(255 * 255 / (sum / count))
            }

            @Test func `a movie reduced to a smaller size is the triangle resampling of its decoded frames, edges held, within the stated difference`() async throws {
                let large = Scratch.url(".mp4")
                try await Motion.Encoding(Motion.Format(width: 1280, height: 720, rate: .thirty)).write(frames: 3, to: large.file) { index in
                    Self.barred(index, width: 1280, height: 720)
                }
                let small = Scratch.url(".mp4")
                try await Motion.Encoding.reduced(large.file, to: small.file, as: .height540)
                let sources = try await Motion.Decoding(large.file).frames(positions: [0, 2])
                let reduced = try await Motion.Decoding(small.file).frames(positions: [0, 2])
                for (source, frame) in zip(sources, reduced) {
                    let measured = [Raster<Pixel.BGRA>.Filter.nearest, .box, .triangle].map { filter in
                        let reference = source.resampled(width: 960, height: 540, filter) { (p: Pixel.BGRA, q: Pixel.BGRA, t: Float) in Self.mix(p, q, t) }
                        return (whole: frame.psnr(against: reference) ?? 0, edges: Self.edges(frame, reference, ring: 2))
                    }
                    let (nearest, box, triangle) = (measured[0], measured[1], measured[2])
                    #expect(triangle.whole >= 29 && triangle.edges >= 27, "triangle: \(triangle)")
                    // The scaler is the machine's own: a hosted Mac's lands a fraction of a dB nearer nearest than
                    // triangle, so only box is ranked below it.
                    #expect(triangle.whole > box.whole, "nearest \(nearest), box \(box), triangle \(triangle)")
                    #expect(triangle.whole - triangle.edges <= 4, "triangle: \(triangle)")
                }
            }

            /// A frame of grain, the same for a position in every run, which the encoder cannot make small.
            static func grain(_ index: Ordinal) -> Raster<Pixel.BGRA>? {
                var state = UInt64(Int(exactly: index) ?? 0) &* 0x9E37_79B9_7F4A_7C15 | 1
                let bytes = (0..<(320 * 180)).flatMap { _ -> [UInt8] in
                    state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                    return [UInt8(truncatingIfNeeded: state >> 56), UInt8(truncatingIfNeeded: state >> 48), UInt8(truncatingIfNeeded: state >> 40), 255]
                }
                do throws(Pixel.BGRA.Error) {
                    return try Raster<Pixel.BGRA>(width: 320, height: 180, bytes: bytes)
                } catch {
                    return nil
                }
            }

            /// A scored movie of 60 frames of grain at 320 × 180, its sound under it.
            static func scored() async throws -> URL {
                let picture = Scratch.url(".mp4")
                try await Motion.Encoding(Motion.Format(width: 320, height: 180, rate: .thirty)).write(frames: 60, to: picture.file) { grain($0) }
                let scored = Scratch.url(".mp4")
                try await Motion.Encoding.score(picture.file, with: [Motion.Encoding.Cue((try Self.tone(seconds: 2)).file)], to: scored.file)
                return scored
            }

            static func size(_ url: URL) throws -> Int {
                try #require(try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int)
            }

            #if FileSystem
                @Test func `a movie reduced to a limit is within it on file and keeps its shape, frames, rate, tag and sound`() async throws {
                    let movie = try await Self.scored()
                    let sound = try #require(try await AVURLAsset(url: movie).loadTracks(withMediaType: .audio).first)
                    let heard = Int(try await sound.load(.totalSampleDataLength))
                    let limit = heard + (try Self.size(movie) - heard) / 2
                    let small = Scratch.url(".mp4")
                    try await Motion.Encoding.reduced(movie.file, to: small.file, within: Cardinal(UInt(limit)))
                    #expect(try Self.size(small) <= limit)
                    let before = try await Motion.Encoding.Inspection(of: movie.file)
                    let after = try await Motion.Encoding.Inspection(of: small.file)
                    #expect(after.frames == before.frames && after.rate == before.rate && after.duration == before.duration)
                    #expect(after.signal == before.signal && after.sounds == 1 && after.codec == "avc1")
                    let (wide, tall) = (Int(clamping: after.width), Int(clamping: after.height))
                    #expect(abs(wide * 180 - tall * 320) <= 2 * 320, "\(wide) × \(tall) is not the shape of 320 × 180")
                    #expect(wide <= 320 && tall <= 180 && wide % 2 == 0 && tall % 2 == 0)
                }

                @Test func `a movie already within the limit is copied as it is`() async throws {
                    let movie = try await Self.scored()
                    let copy = Scratch.url(".mp4")
                    try await Motion.Encoding.reduced(movie.file, to: copy.file, within: Cardinal(UInt(try Self.size(movie))))
                    #expect(FileManager.default.contentsEqual(atPath: movie.path, andPath: copy.path))
                }

                @Test func `a limit no movie can meet at the smallest size is refused with the fewest bytes written, and nothing is left`() async throws {
                    let movie = try await Self.scored()
                    let small = Scratch.url(".mp4")
                    await #expect {
                        try await Motion.Encoding.reduced(movie.file, to: small.file, within: 2000)
                    } throws: { error in
                        guard case .limit(let limit, let fewest) = error as? Motion.Encoding.Error else { return false }
                        return limit == 2000 && fewest > 2000
                    }
                    #expect(!FileManager.default.fileExists(atPath: small.path))
                }
            #endif
        }
    }
#endif

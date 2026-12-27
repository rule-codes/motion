#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import File_Cache
    import File_System
    import Motion_Reel
    import Picture_CPU
    import Picture_Store
    import Testing

    extension Allocations {
        static func reelRectangle(_ x: Double, _ color: Picture.Color) -> Picture.Element {
            let corners: [Picture.Plane.Point<2>] = [.init([x, 1]), .init([x + 3, 1]), .init([x + 3, 4]), .init([x, 4])]
            let sides = zip(corners, corners.dropFirst() + corners.prefix(1)).map { start, end in
                Picture.Plane.Path.Segment.line(.init(start: start, end: end))
            }
            let path = Picture.Plane.Path(subpaths: [.init(start: corners[0], segments: sides, isClosed: true)])
            return .shape(Picture.Shape(path, fill: .init(.solid(color))))
        }

        static let reelPicture: Picture = [reelRectangle(1, Picture.Color(red: 0.8, green: 0.2, blue: 0.1))]
        static let reelSpan = Rational.zero..<Rational(1)
        static let reelPart = Motion.Reel<Int>.Part(0, frames: 3) { _ in Self.reelPicture }
        static let reelLayer = Motion.Reel<Int>.Layer(1, over: reelSpan) { _ in Self.reelPicture }
        static let reel = Motion.Reel<Int>(
            Motion.Format(width: 8, height: 6),
            parts: [reelPart, Motion.Reel<Int>.Part(2, frames: 2) { _ in Self.reelPicture }],
            layers: [reelLayer]
        )
        static let reelKeys: [Int]? = [0]
        static let reelPositions: [Ordinal] = [0, 1]
        static let reelInstants: [Rational] = [.zero, Rate.thirty.centre(of: 1)]
        static let reelProof = Motion.Reel<Int>.Proof(sheets: [Motion.Reel<Int>.Sheet(frames: [0, 1], columns: 2)], stills: [0])
        static let reelStorePath: File.Path = {
            do throws(Path.Error) { return try File.Path(validating: "/tmp/motion-allocations-store") } catch { preconditionFailure("\(error)") }
        }()
        static let reelStore: Picture.Store = {
            do throws(File.System.Create.Directory.Error) {
                try File.Directory(reelStorePath).create.recursive()
                return Picture.Store.cpu(File.Cache(File.Directory(reelStorePath)))
            } catch {
                preconditionFailure("\(error)")
            }
        }()
        static let reelFailure = Motion.Hosting.Picture.Frames.Error.sheet(.count)

        @Test
        func `Motion.Reel.init(_:over:parts:layers:) sequences the parts`() {
            // CEILING: the stack of the parts shown.
            Self.record("Motion.Reel.init(_:over:parts:layers:)", expected: 100) { Benchmark.consume(Motion.Reel<Int>(Self.reel.format, parts: Self.reel.parts, layers: Self.reel.layers)) }
        }

        @Test
        func `Motion.Reel.frames is counted`() {
            // CEILING: the parts are summed through unspecialized generic code of the reel.
            Self.record("Motion.Reel.frames", expected: 2) {
                do { Benchmark.consume(try Self.reel.frames) } catch {}
            }
        }

        @Test
        func `Motion.Reel.place(of:) is counted`() {
            // CEILING: the frame's centre is found in Rational and Integer arithmetic and looked up in the timeline (rule-codes/rate, rule-codes/timeline).
            Self.record("Motion.Reel.place(of:)", expected: 86) { Benchmark.consume(Self.reel.place(of: 3)) }
        }

        @Test
        func `Motion.Reel.positions(of:) lists the positions`() {
            // CEILING: the starts of the parts and the positions.
            Self.record("Motion.Reel.positions(of:)", expected: 7) { Benchmark.consume(Self.reel.positions(of: Self.reelKeys)) }
        }

        @Test
        func `Motion.Reel.positions(during:) lists the positions`() {
            // CEILING: the positions.
            Self.record("Motion.Reel.positions(during:)", expected: 81) { Benchmark.consume(Self.reel.positions(during: Self.reelSpan)) }
        }

        @Test
        func `Motion.Reel.positions(ofLayer:) lists the positions`() {
            // CEILING: the layers kept, their positions, the set and the sorted array.
            Self.record("Motion.Reel.positions(ofLayer:)", expected: 88) { Benchmark.consume(Self.reel.positions(ofLayer: 1)) }
        }

        @Test
        func `Motion.Reel.instants(_:of:) moves the instants`() {
            // CEILING: the positions of the keys and the instants.
            Self.record("Motion.Reel.instants(_:of:)", expected: 87) { Benchmark.consume(Self.reel.instants(Self.reelInstants, of: Self.reelKeys)) }
        }

        @Test
        func `Motion.Reel.layered(_:) keeps the layers`() {
            // CEILING: the layers kept.
            Self.record("Motion.Reel.layered(_:)", expected: 3) { Benchmark.consume(Self.reel.layered([1])) }
        }

        @Test
        func `Motion.Reel.scaled(by:) allocates nothing`() {
            Self.record("Motion.Reel.scaled(by:)", expected: 0) { Benchmark.consume(Self.reel.scaled(by: 0.5)) }
        }

        @Test
        func `Motion.Reel.picture(at:keeping:) builds the picture`() {
            // CEILING: what is kept, the drawings built and the picture's elements.
            Self.record("Motion.Reel.picture(at:keeping:)", expected: 148) { do throws(Motion.Reel<Int>.Error) { Benchmark.consume(try Self.reel.picture(at: 0)) } catch { Issue.record(error) } }
        }

        @Test
        func `Motion.Reel.hosting(_:workers:store:drawing:) makes the frames`() {
            // CEILING: the positions of the keys, the closure's context and the CPU drawing.
            Self.record("Motion.Reel.hosting(_:workers:store:drawing:)", expected: 11) { Benchmark.consume(Self.reel.hosting(Self.reelKeys, workers: 1)) }
        }

        @Test
        func `Motion.Reel.hosting(at:workers:store:drawing:) makes the frames`() {
            // CEILING: the closure's context and the CPU drawing.
            Self.record("Motion.Reel.hosting(at:workers:store:drawing:)", expected: 4) { Benchmark.consume(Self.reel.hosting(at: Self.reelPositions, workers: 1)) }
        }

        @Test
        func `Motion.Reel.failure(_:of:) allocates nothing`() {
            Self.record("Motion.Reel.failure(_:of:)", expected: 0) { Benchmark.consume(Self.reel.failure(Self.reelFailure)) }
        }

        @Test
        func `Motion.Reel.failure(_:at:) allocates nothing`() {
            Self.record("Motion.Reel.failure(_:at:)", expected: 0) { Benchmark.consume(Self.reel.failure(Self.reelFailure, at: Self.reelPositions)) }
        }

        @Test
        func `Motion.Reel.sequence(_:ahead:workers:store:drawing:) makes the feed`() {
            // CEILING: the positions, the frames and the feed.
            Self.record("Motion.Reel.sequence(_:ahead:workers:store:drawing:)", expected: 23) { Benchmark.consume(Self.reel.sequence(Self.reelKeys, workers: 1)) }
        }

        @Test
        func `Motion.Reel.movie(_:ahead:workers:store:drawing:) makes the feed`() {
            // CEILING: the positions, the frames and the feed.
            Self.record("Motion.Reel.movie(_:ahead:workers:store:drawing:)", expected: 23) { Benchmark.consume(Self.reel.movie(Self.reelKeys, workers: 1)) }
        }

        @Test
        func `Motion.Reel.held(every:of:within:) holds the frames`() {
            // CEILING: the positions, the window and the frames held.
            Self.record("Motion.Reel.held(every:of:within:)", expected: 149) { Benchmark.consume(Self.reel.held(every: 2, within: Self.reelPositions)) }
        }

        @Test
        func `Motion.Reel.rate(every:) is counted`() {
            // CEILING: the frequency is divided in Rational arithmetic of allocated Integers (rule-codes/rational).
            Self.record("Motion.Reel.rate(every:)", expected: 13) { do throws(Motion.Take.Error) { Benchmark.consume(try Self.reel.rate(every: 2)) } catch { Issue.record(error) } }
        }

        @Test
        func `Motion.Reel.draft(_:every:within:ahead:workers:store:drawing:) makes the feed`() {
            // CEILING: the frames held, the frames and the feed.
            Self.record("Motion.Reel.draft(_:every:within:ahead:workers:store:drawing:)", expected: 457) { Benchmark.consume(Self.reel.draft(every: 2, workers: 1)) }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Motion.Reel.prints(_:of:workers:store:drawing:) prints the proof`() async {
            // CEILING: the frames are drawn on tasks of a task group, and the sheets and stills written.
            Self.record("Motion.Reel.prints(_:of:workers:store:drawing:)", expected: 653) {
                do throws(Motion.Reel<Int>.Error) { Benchmark.consume(try await Self.reel.prints(Self.reelProof, workers: 1)) } catch { Issue.record(error) }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Motion.Reel.take(of:every:workers:store:drawing:) draws the take`() async {
            // CEILING: the frames are drawn on tasks of a task group and compressed.
            Self.record("Motion.Reel.take(of:every:workers:store:drawing:)", expected: 1608) {
                do throws(Motion.Reel<Int>.Error) { Benchmark.consume(try await Self.reel.take(workers: 1)) } catch { Issue.record(error) }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Motion.Reel.key(of:every:store:) keys the frames`() async {
            // CEILING: each frame's picture is made and keyed on tasks of a task group.
            Self.record("Motion.Reel.key(of:every:store:)", expected: 1441) {
                do throws(Motion.Reel<Int>.Error) { Benchmark.consume(try await Self.reel.key(store: Self.reelStore)) } catch { Issue.record(error) }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Motion.Reel.frames(at:of:workers:store:drawing:) draws the frames`() async {
            // CEILING: the frames are drawn on tasks of a task group.
            Self.record("Motion.Reel.frames(at:of:workers:store:drawing:)", expected: 505) {
                do throws(Motion.Hosting.Picture.Frames.Error) { Benchmark.consume(try await Self.reel.frames(at: Self.reelInstants, workers: 1)) } catch { Issue.record(error) }
            }
        }
    }
#endif

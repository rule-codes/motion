#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Motion_Preview
    import Testing

    extension Allocations {
        static let previewPlayer = Motion.Preview.Player(film: previewFilm, at: .seconds(1))

        @Test
        func `Motion.Preview.Player.init(film:at:) allocates nothing`() {
            Self.record("Motion.Preview.Player.init(film:at:)", expected: 0) { Benchmark.consume(Motion.Preview.Player(film: Self.previewFilm, at: .seconds(1))) }
        }

        @Test
        func `Motion.Preview.Player.playing allocates nothing`() {
            Self.record("Motion.Preview.Player.playing", expected: 0) { Benchmark.consume(Self.previewPlayer.playing) }
        }

        @Test
        func `Motion.Preview.Player.position(at:) is counted`() {
            // CEILING: the film finds the frame shown in Rational and Integer arithmetic (rule-codes/rate).
            Self.record("Motion.Preview.Player.position(at:)", expected: 30) { Benchmark.consume(Self.previewPlayer.position(at: .seconds(2))) }
        }

        @Test
        func `Motion.Preview.Player.toggle(at:) is counted`() {
            // CEILING: the position shown now is found in Rational and Integer arithmetic (rule-codes/rate).
            Self.record("Motion.Preview.Player.toggle(at:)", expected: 30) {
                var player = Self.previewPlayer
                player.toggle(at: .seconds(2))
                Benchmark.consume(player)
            }
        }

        @Test
        func `Motion.Preview.Player.forward(at:) is counted`() {
            // CEILING: the position shown now is found in Rational and Integer arithmetic (rule-codes/rate).
            Self.record("Motion.Preview.Player.forward(at:)", expected: 30) {
                var player = Self.previewPlayer
                player.forward(at: .seconds(2))
                Benchmark.consume(player)
            }
        }

        @Test
        func `Motion.Preview.Player.back(at:) is counted`() {
            // CEILING: the position shown now is found in Rational and Integer arithmetic (rule-codes/rate).
            Self.record("Motion.Preview.Player.back(at:)", expected: 30) {
                var player = Self.previewPlayer
                player.back(at: .seconds(2))
                Benchmark.consume(player)
            }
        }

        @Test
        func `Motion.Preview.Player.previous(at:) is counted`() {
            // CEILING: the position shown now is found in Rational and Integer arithmetic (rule-codes/rate).
            Self.record("Motion.Preview.Player.previous(at:)", expected: 30) {
                var player = Self.previewPlayer
                player.previous(at: .seconds(2))
                Benchmark.consume(player)
            }
        }

        @Test
        func `Motion.Preview.Player.next(at:) is counted`() {
            // CEILING: the position shown now is found in Rational and Integer arithmetic (rule-codes/rate).
            Self.record("Motion.Preview.Player.next(at:)", expected: 30) {
                var player = Self.previewPlayer
                player.next(at: .seconds(2))
                Benchmark.consume(player)
            }
        }

        @Test
        func `Motion.Preview.Player.seek(to:at:) allocates nothing`() {
            Self.record("Motion.Preview.Player.seek(to:at:)", expected: 0) {
                var player = Self.previewPlayer
                player.seek(to: 5, at: .seconds(2))
                Benchmark.consume(player)
            }
        }

        @Test
        func `Motion.Preview.Player.replace(with:at:) is counted`() {
            // CEILING: the position shown now is found in Rational and Integer arithmetic (rule-codes/rate).
            Self.record("Motion.Preview.Player.replace(with:at:)", expected: 30) {
                var player = Self.previewPlayer
                player.replace(with: Self.previewFilm, at: .seconds(2))
                Benchmark.consume(player)
            }
        }
    }
#endif

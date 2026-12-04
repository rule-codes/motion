#if Formatter
    import Motion
    import Motion_Preview
    import Testing

    @Suite struct `Preview Tests` {
        static func film(
            frames: Cardinal = 300,
            rate: Rate = .thirty,
            marks: [Motion.Preview.Film.Mark] = [.init("open", at: 0), .init("middle", at: 100), .init("close", at: 250)],
            attention: Ordinal? = nil
        ) -> Motion.Preview.Film {
            Motion.Preview.Film(width: 64, height: 36, rate: rate, frames: frames, marks: marks, attention: attention) { _ in nil }
        }

        @Test func `the frame shown is the elapsed time in frames from where play began, looping over the film`() {
            let film = Self.film()
            #expect(film.shown(after: .zero, from: 0) == 0)
            #expect(film.shown(after: .milliseconds(33), from: 0) == 0)
            #expect(film.shown(after: .nanoseconds(33_333_334), from: 0) == 1)
            #expect(film.shown(after: .seconds(1), from: 0) == 30)
            #expect(film.shown(after: .seconds(10), from: 0) == 0)
            #expect(film.shown(after: .seconds(1), from: 290) == 20)
            #expect(film.shown(after: .seconds(-1), from: 5) == 5)
            #expect(Self.film(frames: 0).shown(after: .seconds(3), from: 0) == 0)
        }

        @Test func `at an inexact rate the frame shown never drifts from the exact frame starts`() {
            let film = Self.film(frames: 1_000_000, rate: .ntsc)
            #expect(film.shown(after: .seconds(1001), from: 0) == 30000)
            #expect(film.shown(after: .seconds(1001) - .nanoseconds(1), from: 0) == 29999)
        }

        @Test func `a frame falls in the last mark at or before it, and in none before the first`() {
            let film = Self.film(marks: [.init("late", at: 250), .init("early", at: 10), .init("middle", at: 100)])
            #expect(film.marks.map(\.name) == ["early", "middle", "late"])
            #expect(film.mark(of: 0) == nil)
            #expect(film.mark(of: 10)?.name == "early")
            #expect(film.mark(of: 99)?.name == "early")
            #expect(film.mark(of: 100)?.name == "middle")
            #expect(film.mark(of: 299)?.name == "late")
        }

        @Test func `the previous mark is the last that starts before the frame, the next the first after it and inside the film`() {
            let film = Self.film(marks: [.init("open", at: 0), .init("middle", at: 100), .init("beyond", at: 400)])
            #expect(film.mark(before: 150) == 100)
            #expect(film.mark(before: 100) == 0)
            #expect(film.mark(before: 0) == nil)
            #expect(film.mark(after: 0) == 100)
            #expect(film.mark(after: 100) == nil)
        }

        @Test func `a replacing film takes the playhead to its attention, or keeps it there clamped to its length`() {
            #expect(Self.film(attention: 42).landing(from: 200) == 42)
            #expect(Self.film(attention: 900).landing(from: 200) == 299)
            #expect(Self.film().landing(from: 200) == 200)
            #expect(Self.film(frames: 120).landing(from: 200) == 119)
            #expect(Self.film(frames: 0).landing(from: 200) == 0)
        }

        @Test func `each mark's cell in the strip is as wide as its share of the film, and a mark past the end has none`() {
            let film = Self.film(marks: [.init("open", at: 0), .init("middle", at: 100), .init("same", at: 100), .init("close", at: 250), .init("beyond", at: 300)])
            let cells = film.cells(across: 600)
            #expect(cells.map(\.mark.name) == ["open", "same", "close"])
            #expect(cells.map(\.x) == [0, 200, 500])
            #expect(cells.map(\.width) == [200, 300, 100])
            let late = Self.film(marks: [.init("late", at: 150)]).cells(across: 300)
            #expect(late == [.init(mark: .init("late", at: 150), x: 150, width: 150)])
        }

        @Test func `a point in the strip is the frame under it, and the playhead stands at the centre of its frame`() {
            let film = Self.film()
            #expect(film.position(at: 0, across: 600) == 0)
            #expect(film.position(at: 301, across: 600) == 150)
            #expect(film.position(at: 600, across: 600) == 299)
            #expect(film.position(at: -20, across: 600) == 0)
            #expect(film.x(of: 150, across: 600) == 301)
        }

        @Test func `the readout is the mark, the frame of the frames and the frame's start in seconds`() {
            let film = Self.film()
            #expect(film.readout(at: 150) == "middle · 150/300 · 5.00 s")
            #expect(Self.film(marks: []).readout(at: 15) == "15/300 · 0.50 s")
        }

        @Test func `a player starts playing at the attention, pauses where it is, and plays on from there`() {
            var player = Motion.Preview.Player(film: Self.film(attention: 30), at: .seconds(5))
            #expect(player.playing)
            #expect(player.position(at: .seconds(6)) == 60)
            player.toggle(at: .seconds(6))
            #expect(!player.playing)
            #expect(player.position(at: .seconds(60)) == 60)
            player.toggle(at: .seconds(60))
            #expect(player.position(at: .seconds(61)) == 90)
        }

        @Test func `stepping pauses and moves one frame, wrapping at either end`() {
            var player = Motion.Preview.Player(film: Self.film(), at: .zero)
            player.back(at: .zero)
            #expect(!player.playing)
            #expect(player.position(at: .seconds(9)) == 299)
            player.forward(at: .seconds(9))
            #expect(player.position(at: .seconds(9)) == 0)
            player.forward(at: .seconds(9))
            #expect(player.position(at: .seconds(9)) == 1)
        }

        @Test func `jumping to a mark and seeking keep playing from the new frame`() {
            var player = Motion.Preview.Player(film: Self.film(), at: .zero)
            player.next(at: .seconds(1))
            #expect(player.position(at: .seconds(1)) == 100)
            player.next(at: .seconds(1))
            #expect(player.position(at: .seconds(2)) == 280)
            player.previous(at: .seconds(2))
            #expect(player.position(at: .seconds(2)) == 250)
            player.seek(to: 999, at: .seconds(3))
            #expect(player.position(at: .seconds(3)) == 299)
            #expect(player.playing)
        }

        @Test func `a replaced film plays on from its landing, and a paused player stays paused there`() {
            var player = Motion.Preview.Player(film: Self.film(), at: .zero)
            player.replace(with: Self.film(frames: 50), at: .seconds(4))
            #expect(player.film.frames == 50)
            #expect(player.position(at: .seconds(4)) == 49)
            #expect(player.position(at: .seconds(5)) == 29)
            player.toggle(at: .seconds(5))
            player.replace(with: Self.film(attention: 7), at: .seconds(8))
            #expect(!player.playing)
            #expect(player.position(at: .seconds(20)) == 7)
        }
    }
#endif

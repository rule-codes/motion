#if Window && canImport(AppKit)
    import AppKit
    import Motion
    import Clock_Interposed
    import Motion_SwiftUI_AppKit

    enum Fixture {}

    extension Fixture {
        static func line(_ key: String, _ value: Any) { print("\(key)=\(value)") }

        static func attempt(_ key: String, _ body: () throws(Clock.Interposed.Error) -> Void) {
            do throws(Clock.Interposed.Error) {
                try body()
                line(key, "done")
            } catch {
                line(key, error)
            }
        }

        /// Steps the process's clock by frames at 30000/1001.
        static func frames() {
            let clock: Clock.Interposed
            do throws(Clock.Interposed.Error) {
                clock = try Clock.Interposed()
            } catch {
                line("error", error)
                return
            }
            clock.freeze()
            attempt("starts") { () throws(Clock.Interposed.Error) in
                let starts = [1, 2, 3, 30_000].map { (frame: Integer) in Rate.ntsc.elapsed(at: frame) }
                line("frames", starts == [.nanoseconds(33_366_666), .nanoseconds(66_733_333), .nanoseconds(100_100_000), .seconds(1001)])
                try clock.advance(to: Integer(Int.max), at: .ntsc)
            }
            attempt("frame") { () throws(Clock.Interposed.Error) in try clock.advance(to: 30_000, at: .ntsc) }
            line("exact", clock.elapsed == .seconds(1001))
            attempt("later") { () throws(Clock.Interposed.Error) in try clock.advance(to: 1, at: .ntsc, from: clock.now) }
            line("from", clock.elapsed == .seconds(1001) + .nanoseconds(33_366_666))
            attempt("earlier") { () throws(Clock.Interposed.Error) in try clock.advance(to: 1, at: .ntsc) }
        }
    }
#endif

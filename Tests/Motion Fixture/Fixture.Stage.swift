#if Window && canImport(AppKit)
    import AppKit
    import Motion
    import Motion_SwiftUI_AppKit
    import Observation
    import QuartzCore
    import SwiftUI

    extension Fixture {
        @MainActor @Observable final class Model {
            var started = false
            var position = 0
        }

        struct Steps: View {
            let position: Int
        }

        struct Stepping: View {
            let model: Model
        }

        struct Stage: View {
            let model: Model
        }

        struct Slide: NSViewRepresentable {
            let started: Bool
        }
    }

    extension Fixture.Stage {
        var body: some View {
            VStack(spacing: 0) {
                ZStack(alignment: .leading) {
                    Color.white
                    Color.black.frame(width: model.started ? 200 : 0).animation(.linear(duration: 1), value: model.started)
                }
                .frame(width: 200, height: 20)
                Fixture.Slide(started: model.started).frame(width: 200, height: 20)
            }
        }
    }

    extension Fixture.Steps {
        var body: some View {
            VStack(spacing: 0) {
                ZStack(alignment: .leading) {
                    Color.white
                    Color.black.frame(width: Double(min(200, 10 * position)))
                }
                .frame(width: 200, height: 20)
                Color(.sRGB, red: Double(position % 4) / 3, green: Double(position % 3) / 2, blue: Double(position % 2), opacity: 1)
                    .frame(width: 200, height: 20)
            }
        }
    }

    extension Fixture.Stepping {
        var body: some View { Fixture.Steps(position: model.position) }
    }

    extension Fixture.Slide {
        func makeNSView(context: Context) -> NSView {
            let view = NSView()
            view.wantsLayer = true
            view.layer?.backgroundColor = NSColor.white.cgColor
            let square = CALayer()
            square.backgroundColor = NSColor.black.cgColor
            square.anchorPoint = .zero
            square.frame = CGRect(x: 0, y: 0, width: 20, height: 20)
            view.layer?.addSublayer(square)
            return view
        }

        func updateNSView(_ view: NSView, context: Context) {
            guard started, let square = view.layer?.sublayers?.first, square.animation(forKey: "slide") == nil else { return }
            let slide = CABasicAnimation(keyPath: "position.x")
            slide.fromValue = 0
            slide.toValue = 180
            slide.duration = 1
            slide.timingFunction = CAMediaTimingFunction(name: .linear)
            slide.fillMode = .both
            slide.isRemovedOnCompletion = false
            square.add(slide, forKey: "slide")
        }
    }

    extension Fixture {
        @MainActor static func live(settle: Duration, frames: Cardinal) async {
            let model = Model()
            do throws(Motion.Hosting.Live.Error) {
                let tenth = try rate()
                let live = try await Motion.Hosting.Live(Stage(model: model), width: 200, height: 40, rate: tenth, warm: .milliseconds(300), settle: settle)
                var frame = Ordinal.zero
                var first: Double?
                while frame < Ordinal(frames) {
                    var uptime = 0.0
                    let raster = try await live.frame { _ in
                        model.started = true
                        uptime = CACurrentMediaTime()
                    }
                    first = first ?? uptime
                    let bar = raster.row(10)?.count { $0.red < 128 } ?? 0
                    let slide = raster.row(30).flatMap { row in row.firstIndex { $0.red < 128 }.map { $0 - row.startIndex } } ?? -1
                    let since = Int(((uptime - (first ?? uptime)) * 1_000_000).rounded())
                    let digest = raster.bytes.reduce(14_695_981_039_346_656_037 as UInt64) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
                    line("frame", "\(frame) \(bar) \(slide) \(since) \(digest)")
                    frame = frame.successor.saturating()
                }
                line("position", live.position)
                live.close()
                do throws(Motion.Hosting.Live.Error) {
                    _ = try await live.frame()
                    line("closed", "drew")
                } catch {
                    line("closed", error)
                }
            } catch {
                line("error", error)
            }
        }

        @MainActor static func screenless(frames: Cardinal) async {
            let model = Model()
            do throws(Motion.Hosting.Live.Error) {
                let live = try await Motion.Hosting.Live(Stepping(model: model), width: 200, height: 40, rate: try rate(), warm: .milliseconds(300))
                let take = try await live.take(frames) { position in model.position = Int(exactly: position) ?? 0 }
                live.close()
                line("count", take.frames.count)
                for (index, recorded) in take.frames.enumerated() {
                    let drawn = Motion.Hosting.Cache.raster(Steps(position: index), width: 200, height: 40)
                    let before = index > 0 ? Motion.Hosting.Cache.raster(Steps(position: index - 1), width: 200, height: 40) : nil
                    line("frame", "\(index) \(drawn.map { Motion.Take.Frame($0) == recorded } ?? false) \(before.map { Motion.Take.Frame($0) == recorded } ?? false)")
                }
            } catch {
                line("error", error)
            }
        }

        static func rate() throws(Motion.Hosting.Live.Error) -> Rate {
            do throws(Rate.Error) {
                return try Rate(10)
            } catch {
                throw .window("ten a second is a rate")
            }
        }
    }
#endif

#if Window && canImport(AppKit)
    import AppKit
    import CoreGraphics
    import Foundation
    import Motion
    import Motion_SwiftUI_AppKit
    import SwiftUI
    import Test_Apple
    import Standard_Library_Extensions_Test_Support
    import Testing

    extension `Screen Tests` {
        @MainActor
        @Suite(
            .enabled(if: CGPreflightScreenCaptureAccess(), "needs Screen Recording permission"),
            .serialized,
            .hang,
            .deadline(.seconds(300))
        )
        struct `Live Tests` {
            static func ended(_ found: [String: [String]], sourceLocation: SourceLocation = #_sourceLocation) {
                guard found["error"] != nil || found["status"] != ["exit 0"] else { return }
                let said = [found["status"], found["error"], found["stderr"]].map { ($0 ?? []).joined(separator: "; ") }
                Issue.record("the fixture ended \(said[0]), error \(said[1]), stderr \(said[2].split(whereSeparator: \.isNewline).joined(separator: " | "))", sourceLocation: sourceLocation)
            }

            static func frames(_ found: [String: [String]]) -> [[String]] {
                (found["frame"] ?? []).map { $0.split(separator: " ").map(String.init) }
            }

            @Test func `each frame advances the view's own animations by exactly one frame's duration, SwiftUI's and Core Animation's alike`() async {
                let found = await Fixture.run(["live", "120", "12"], inserting: true)
                let frames = Self.frames(found)
                Self.ended(found)
                #expect(frames.count == 12)
                let bars = frames.map { Int($0[1]) ?? -1 }
                let slides = frames.map { Int($0[2]) ?? -1 }
                #expect(frames.map { $0[0] } == (0..<12).map { "\($0)" })
                let steps = zip(bars, bars.dropFirst()).filter { $0.0 > 0 && $0.1 < 200 }.map { $0.1 - $0.0 }
                #expect(steps.count >= 6, "the bar's widths: \(bars)")
                #expect(steps.allSatisfy { abs($0 - 20) <= 1 }, "the bar's widths: \(bars)")
                #expect(slides.indices.allSatisfy { abs(slides[$0] - min(180, 18 * $0)) <= 1 }, "the square's starts: \(slides)")
                #expect(frames.map { Int($0[3]) ?? -1 } == (0..<12).map { $0 * 100_000 })
                #expect(found["position"] == ["12"])
            }

            @Test func `the wall time a frame takes changes nothing: a run that waits 60 ms a frame and one that waits 400 ms draw the same pictures`() async {
                let first = await Fixture.run(["live", "60", "6"], inserting: true)
                let second = await Fixture.run(["live", "400", "6"], inserting: true)
                let (quick, slow) = (Self.frames(first), Self.frames(second))
                #expect(first["error"] == nil && second["error"] == nil, "\(first["error"] ?? []) \(second["error"] ?? [])")
                #expect(quick.count == 6)
                #expect(quick == slow)
            }

            @Test func `the same run draws the same pictures every time, an animation begun by a change included`() async {
                var runs: [[[String]]] = []
                for _ in 0..<8 { runs.append(Self.frames(await Fixture.run(["live", "40", "4"], inserting: true))) }
                #expect(runs[0].count == 4)
                #expect(runs.allSatisfy { $0 == runs[0] }, "\(runs.map { $0.map { $0[1] } })")
            }

            @Test func `each frame of a take is the screenless draw of the view at that frame's position, never the frame before`() async {
                let found = await Fixture.run(["screenless", "8"], inserting: true)
                Self.ended(found)
                #expect(found["count"] == ["8"])
                let frames = Self.frames(found)
                #expect(frames.map { $0[0] } == (0..<8).map { "\($0)" })
                #expect(frames.allSatisfy { $0[1] == "true" && $0[2] == "false" }, "\(frames)")
            }

            @Test func `without the interposition library in the process the host refuses to start, and a closed host draws nothing`() async {
                let absent = await Fixture.run(["live", "60", "1"], inserting: false)["error"] ?? []
                #expect(absent.count == 1 && absent.allSatisfy { $0.hasPrefix("clock(") && $0.hasSuffix("Error.absent)") }, "\(absent)")
                let closed = await Fixture.run(["live", "60", "1"], inserting: true)
                #expect(closed["closed"] == ["closed"])
            }

            @Test func `a size that is not whole points, too narrow or beyond the window server is refused before anything is shown`() async {
                let scale = Int(NSScreen.main?.backingScaleFactor ?? 1)
                let narrow = Cardinal(UInt(14 * scale))
                await #expect(throws: Motion.Hosting.Live.Error.size(width: narrow, height: 40)) {
                    _ = try await Motion.Hosting.Live(Color.white, width: narrow, height: 40, rate: .thirty)
                }
                await #expect(throws: Motion.Hosting.Live.Error.size(width: .max, height: 40)) {
                    _ = try await Motion.Hosting.Live(Color.white, width: .max, height: 40, rate: .thirty)
                }
                if scale > 1 {
                    await #expect(throws: Motion.Hosting.Live.Error.size(width: 201, height: 40)) {
                        _ = try await Motion.Hosting.Live(Color.white, width: 201, height: 40, rate: .thirty)
                    }
                }
            }
        }
    }
#endif

#if Window && canImport(AppKit)
    import CoreGraphics
    import Motion
    import Test_Apple
    import Testing

    @testable import Motion_SwiftUI_AppKit

    /// The hosts' waits, whose limits are swift-executors' `Executor.Timeout`: none of these needs the screen.
    @MainActor @Suite(.serialized, .timeLimit(.minutes(1)), .deadline(.seconds(120)))
    struct `Wait Tests` {
        @Test func `a capture that throws ends the frame there, with what it threw, and no further capture is taken`() async {
            var shots = 0
            await #expect(throws: Motion.Hosting.Live.Error.capture(frame: 3, "late")) {
                _ = try await Motion.Hosting.Live.settled(3, number: 7, width: 64, height: 8, scale: 2, between: .zero) { () async throws(Motion.Hosting.Live.Error) -> CGImage? in
                    shots += 1
                    throw .capture(frame: 3, "late")
                } reason: {
                    "none"
                }
            }
            #expect(shots == 1)
        }
    }
#endif

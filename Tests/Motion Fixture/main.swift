#if Window && canImport(AppKit)
    import AppKit
    import Motion
    import Clock_Interposed
    import Motion_SwiftUI_AppKit

    let arguments = CommandLine.arguments

    let parent = getppid()
    Foundation.Thread.detachNewThread {
        var waited = 0
        while getppid() == parent, waited < 120 {
            sleep(1)
            waited += 1
        }
        Fixture.line("error", getppid() == parent ? "overdue" : "orphaned")
        exit(3)
    }
    switch arguments.dropFirst().first {
    case "frames":
        Fixture.frames()

    case "live":
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        _ = Task { @MainActor in
            await Fixture.live(settle: .milliseconds(Int(arguments[2]) ?? 120), frames: Cardinal(UInt(arguments[3]) ?? 6))
            exit(0)
        }
        application.run()

    case "screenless":
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        _ = Task { @MainActor in
            await Fixture.screenless(frames: Cardinal(UInt(arguments[2]) ?? 6))
            exit(0)
        }
        application.run()

    default:
        Fixture.line("error", "no mode")
    }
#endif

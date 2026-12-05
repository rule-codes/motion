#if Formatter
    public import Motion

    #if canImport(AppKit)
        import AppKit
        import SwiftUI
    #endif

    extension Motion {
        public enum Preview {}
    }

    #if canImport(AppKit)
        extension Motion.Preview {
            @MainActor public static func run(
                title: String,
                placement: Placement = .front,
                films: some AsyncSequence<Film, Never> & Sendable
            ) -> Never {
                let application = NSApplication.shared
                application.setActivationPolicy(.regular)
                let quit = NSMenuItem(title: "Quit " + title, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
                let item = NSMenuItem()
                item.submenu = NSMenu()
                item.submenu?.addItem(quit)
                application.mainMenu = NSMenu()
                application.mainMenu?.addItem(item)
                let stage = Stage()
                let window = NSWindow(
                    contentRect: NSRect(x: 0, y: 0, width: 640, height: 360 + Stage.strip + Stage.line),
                    styleMask: [.titled, .closable, .miniaturizable, .resizable],
                    backing: .buffered,
                    defer: false
                )
                window.isReleasedWhenClosed = false
                window.title = title
                window.identifier = NSUserInterfaceItemIdentifier(Stage.identifier)
                window.contentView = NSHostingView(rootView: Viewer(stage: stage))
                window.center()
                _ = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { _ in
                    exit(0)
                }
                switch placement {
                case .front:
                    window.makeKeyAndOrderFront(nil)
                    application.activate()

                case .behind:
                    window.orderFront(nil)
                }
                stage.follow(films)
                application.run()
                exit(0)
            }
        }
    #endif
#endif

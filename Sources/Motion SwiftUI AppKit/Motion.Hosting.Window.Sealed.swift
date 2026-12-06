#if Window && canImport(AppKit)
    import AppKit

    extension Motion.Hosting.Window {
        /// A window that drops every pointer event and reports the pointer far outside it, so no
        /// view it hosts ever learns where the pointer is.
        final class Sealed: AppKit.NSWindow {}
    }

    extension Motion.Hosting.Window.Sealed {
        override var mouseLocationOutsideOfEventStream: CGPoint { CGPoint(x: -100_000, y: -100_000) }

        override func sendEvent(_ event: AppKit.NSEvent) {
            switch event.type {
            case .mouseMoved, .mouseEntered, .mouseExited, .cursorUpdate, .leftMouseDown, .leftMouseUp, .leftMouseDragged,
                .rightMouseDown, .rightMouseUp, .rightMouseDragged, .otherMouseDown, .otherMouseUp, .otherMouseDragged, .scrollWheel:
                return

            default:
                super.sendEvent(event)
            }
        }
    }
#endif

#if Window && canImport(AppKit)
    import AppKit
    import SwiftUI

    struct Remembering: NSViewRepresentable {
        let shade: Double
    }

    extension Remembering {
        func makeNSView(context: Context) -> NSView {
            let view = NSView()
            view.wantsLayer = true
            view.layer?.backgroundColor = NSColor(white: shade, alpha: 1).cgColor
            return view
        }

        func updateNSView(_ view: NSView, context: Context) {}
    }
#endif

#if Window && canImport(AppKit)
    import AppKit
    import Motion
    import Thread
    import Raster_CoreGraphics
    import Motion_Screen_Capture
    import SwiftUI

    extension Motion.Hosting.Window {
        @MainActor final class Kept {
            var window: Sealed?

            var capture: Motion.Hosting.Capture?

            var drawing = false

            var waiting: [CheckedContinuation<Void, Never>] = []

            var forgetting = false

            var opened = 0
        }
    }

    extension Motion.Hosting.Window.Kept {
        func forget() {
            guard !drawing else {
                forgetting = true
                return
            }
            close()
        }

        func close() {
            window?.close()
            window = nil
            capture = nil
        }

        func turn() async {
            guard drawing else {
                drawing = true
                return
            }
            await withCheckedContinuation { waiting.append($0) }
        }

        func done() {
            drawing = false
            if forgetting {
                forgetting = false
                close()
            }
            guard !waiting.isEmpty else { return }
            drawing = true
            waiting.removeFirst().resume()
        }

        func ready(width: Int, height: Int) async -> (Motion.Hosting.Window.Sealed, Motion.Hosting.Capture)? {
            let size = NSSize(width: width / Motion.Hosting.Window.scale, height: height / Motion.Hosting.Window.scale + 1)
            if let window, let capture, window.frame.size == size { return (window, capture) }
            close()
            _ = NSApplication.shared
            let window = Motion.Hosting.Window.Sealed(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
            opened += 1
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: .aqua)
            window.colorSpace = .sRGB
            window.hasShadow = false
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) - 1)
            window.orderFrontRegardless()
            await Thread::Thread.Timeout.pause(.milliseconds(200))
            let number = window.windowNumber
            let asked = await Thread::Thread.Timeout.answer(within: Motion.Hosting.Window.limit) { @MainActor in await Motion.Hosting.Capture.window(number) }
            guard case .success(let capture)? = asked else {
                window.close()
                return nil
            }
            self.window = window
            self.capture = capture
            return (window, capture)
        }

        func raster(_ view: some SwiftUI.View, width: Cardinal, height: Cardinal) async -> Raster<Pixel.BGRA>? {
            guard let width = Int(exactly: width), let height = Int(exactly: height), width <= Int(Int32.max), height <= Int(Int32.max) else { return nil }
            let scale = Motion.Hosting.Window.scale
            guard width % scale == 0, height % scale == 0, width >= 16 * scale else { return nil }
            await turn()
            defer { done() }
            guard let (window, capture) = await ready(width: width, height: height) else { return nil }
            Motion.Hosting.Window.count += 1
            let fence = Motion.Hosting.Window.digits(Motion.Hosting.Window.count)
            let cell = Double(width) / 16
            let host = NSHostingView(
                rootView: VStack(spacing: 0) {
                    view.frame(width: Double(width), height: Double(height))
                    HStack(spacing: 0) {
                        ForEach(0..<16, id: \.self) { index in Motion.Hosting.Window.colour(fence[index]).frame(width: cell, height: Double(scale)) }
                    }
                    .frame(width: Double(width), height: Double(scale))
                }
                .allowsHitTesting(false)
                .scaleEffect(1 / Double(scale), anchor: .topLeading)
                .frame(width: Double(width / scale), height: Double(height / scale + 1), alignment: .topLeading)
            )
            window.contentView = host
            host.wantsLayer = true
            host.layer?.speed = 0
            host.layoutSubtreeIfNeeded()
            host.display()
            CATransaction.flush()
            for _ in 0..<400 {
                let asked = await Thread::Thread.Timeout.answer(within: Motion.Hosting.Window.limit) { @MainActor in await capture.image(width: width, height: height + scale) }
                guard case .success(let image)? = asked, let fenced = Raster<Pixel.BGRA>(image: image) else { return nil }
                let bytes = fenced.bytes
                let row = (height + scale / 2) * width
                let shown = (0..<16).map { index -> Int? in
                    let probe = (row + Int((Double(index) + 0.5) * cell)) * 4
                    return Motion.Hosting.Window.digit(red: bytes[probe + 2], green: bytes[probe + 1], blue: bytes[probe])
                }
                if shown == fence.map(Optional.some) {
                    return Motion.Hosting.Window.picture(fenced, rows: Cardinal(UInt(height)))
                }
                await Thread::Thread.Timeout.pause(.milliseconds(2))
            }
            return nil
        }
    }
#endif

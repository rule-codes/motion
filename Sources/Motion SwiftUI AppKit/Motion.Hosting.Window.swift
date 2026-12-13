#if Window && canImport(AppKit)
    import AppKit
    public import Motion
    import Thread
    import Raster_CoreGraphics
    import Motion_Screen_Capture
    public import SwiftUI

    extension Motion.Hosting {
        @MainActor public enum Window {
        }
    }

    extension Motion.Hosting.Window {
        static var window: Sealed?

        static var capture: Motion.Hosting.Capture?

        static var count = 0

        static var drawing = false

        static var waiting: [CheckedContinuation<Void, Never>] = []

        static var forgetting = false

        static var opened = 0

        static var limit: Swift.Duration = .seconds(10)
    }

    extension Motion.Hosting.Window {
        public static func forget() {
            guard !drawing else {
                forgetting = true
                return
            }
            close()
        }

        static func close() {
            window?.close()
            window = nil
            capture = nil
        }

        static func turn() async {
            guard drawing else {
                drawing = true
                return
            }
            await withCheckedContinuation { waiting.append($0) }
        }

        static func done() {
            drawing = false
            if forgetting {
                forgetting = false
                close()
            }
            guard !waiting.isEmpty else { return }
            drawing = true
            waiting.removeFirst().resume()
        }

        static func digits(_ number: Int) -> [Int] { (0..<16).map { number >> (2 * $0) & 3 } }

        static func digit(red: UInt8, green: UInt8, blue: UInt8) -> Int? {
            switch (red > 200, green > 200, blue > 200, red < 50, green < 50, blue < 50) {
            case (false, false, false, true, true, true): 0
            case (true, false, false, false, true, true): 1
            case (false, true, false, true, false, true): 2
            case (false, false, true, true, true, false): 3
            default: nil
            }
        }

        static func colour(_ digit: Int) -> Color {
            Color(.sRGB, red: digit == 1 ? 1 : 0, green: digit == 2 ? 1 : 0, blue: digit == 3 ? 1 : 0)
        }

        static var scale: Int { Int(NSScreen.main?.backingScaleFactor ?? 1) }

        static func ready(width: Int, height: Int) async -> (Sealed, Motion.Hosting.Capture)? {
            let size = NSSize(width: width / scale, height: height / scale + 1)
            if let window, let capture, window.frame.size == size { return (window, capture) }
            close()
            _ = NSApplication.shared
            let window = Sealed(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
            opened += 1
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: .aqua)
            window.colorSpace = .sRGB
            window.hasShadow = false
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) - 1)
            window.orderFrontRegardless()
            await Thread::Thread.Timeout.pause(.milliseconds(200))
            let number = window.windowNumber
            let asked = await Thread::Thread.Timeout.answer(within: limit) { @MainActor in await Motion.Hosting.Capture.window(number) }
            guard case .success(let capture)? = asked else {
                window.close()
                return nil
            }
            self.window = window
            self.capture = capture
            return (window, capture)
        }

        public static func raster(_ view: some SwiftUI.View, width: Cardinal, height: Cardinal) async -> Raster<Pixel.BGRA>? {
            guard let width = Int(exactly: width), let height = Int(exactly: height), width <= Int(Int32.max), height <= Int(Int32.max) else { return nil }
            let scale = scale
            guard width % scale == 0, height % scale == 0, width >= 16 * scale else { return nil }
            await turn()
            defer { done() }
            guard let (window, capture) = await ready(width: width, height: height) else { return nil }
            count += 1
            let fence = digits(count)
            let cell = Double(width) / 16
            let host = NSHostingView(
                rootView: VStack(spacing: 0) {
                    view.frame(width: Double(width), height: Double(height))
                    HStack(spacing: 0) {
                        ForEach(0..<16, id: \.self) { index in colour(fence[index]).frame(width: cell, height: Double(scale)) }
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
                let asked = await Thread::Thread.Timeout.answer(within: limit) { @MainActor in await capture.image(width: width, height: height + scale) }
                guard case .success(let image)? = asked, let fenced = Raster<Pixel.BGRA>(image: image) else { return nil }
                let bytes = fenced.bytes
                let row = (height + scale / 2) * width
                let shown = (0..<16).map { index -> Int? in
                    let probe = (row + Int((Double(index) + 0.5) * cell)) * 4
                    return digit(red: bytes[probe + 2], green: bytes[probe + 1], blue: bytes[probe])
                }
                if shown == fence.map(Optional.some) {
                    return Self.picture(fenced, rows: Cardinal(UInt(height)))
                }
                await Thread::Thread.Timeout.pause(.milliseconds(2))
            }
            return nil
        }
    }

    extension Motion.Hosting.Window {
        static func picture(_ fenced: Raster<Pixel.BGRA>, rows: Cardinal) -> Raster<Pixel.BGRA>? {
            do throws(Raster<Pixel.BGRA>.Error) {
                return try fenced.cropped(to: .init(x: 0, y: 0, width: fenced.width, height: rows))
            } catch {
                return nil
            }
        }
    }
#endif

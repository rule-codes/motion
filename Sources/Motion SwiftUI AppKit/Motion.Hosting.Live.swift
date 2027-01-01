#if Window && canImport(AppKit)
    import AppKit
    import Dispatch
    import Thread
    public import Motion
    import Raster_CoreGraphics
    import Clock_Interposed
    import Motion_Screen_Capture
    public import SwiftUI

    extension Motion.Hosting {
        @MainActor public final class Live {
            let window: Motion.Hosting.Window.Sealed
            let screen: Motion.Hosting.Capture
            let fence: Fence
            let clock: Clock.Interposed
            let origin: Clock.Interposed.Instant
            let width: Int
            let height: Int
            let scale: Int
            let settle: Swift.Duration

            public let rate: Rate

            public private(set) var position: Ordinal

            var closed = false

            public init(
                _ view: some SwiftUI.View,
                width: Cardinal,
                height: Cardinal,
                rate: Rate,
                warm: Swift.Duration = .milliseconds(800),
                settle: Swift.Duration = .milliseconds(120)
            ) async throws(Error) {
                let scale = Motion.Hosting.Window.scale
                guard let wide = Int(exactly: width), let tall = Int(exactly: height), wide <= Int(Int32.max), tall <= Int(Int32.max),
                    wide % scale == 0, tall % scale == 0, wide >= 16 * scale
                else { throw .size(width: width, height: height) }
                let fence = Fence()
                let size = NSSize(width: wide / scale, height: tall / scale + 1)
                _ = NSApplication.shared
                let window = Motion.Hosting.Window.Sealed(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
                window.isReleasedWhenClosed = false
                window.appearance = NSAppearance(named: .aqua)
                window.colorSpace = .sRGB
                window.hasShadow = false
                window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) - 1)
                let host = NSHostingView(
                    rootView: VStack(spacing: 0) {
                        view.frame(width: Double(wide), height: Double(tall))
                        Fence.Band(fence: fence, cell: Double(wide) / 16, height: Double(scale))
                    }
                    .allowsHitTesting(false)
                    .scaleEffect(1 / Double(scale), anchor: .topLeading)
                    .frame(width: size.width, height: size.height, alignment: .topLeading)
                )
                window.contentView = host
                window.orderFrontRegardless()
                await Thread::Thread.Timeout.pause(max(warm, .milliseconds(200)), measured: .kernel)
                let limit = Motion.Hosting.Window.limit
                let screen: Motion.Hosting.Capture
                let number = window.windowNumber
                switch await Thread::Thread.Timeout.answer(within: limit, measured: .kernel, { @MainActor in await Motion.Hosting.Capture.window(number) }) {
                case .success(let found)?:
                    screen = found

                case .failure(let failure)?:
                    window.close()
                    throw .window(failure.reason)

                case nil:
                    window.close()
                    throw .window("the window server did not say what can be captured within \(limit)")
                }
                let clock: Clock.Interposed
                do throws(Clock.Interposed.Error) {
                    clock = try Clock.Interposed()
                } catch {
                    window.close()
                    throw .clock(error)
                }
                clock.freeze()
                host.wantsLayer = true
                host.layer?.speed = 0
                host.layer?.timeOffset = 0
                CATransaction.flush()
                self.window = window
                self.screen = screen
                self.fence = fence
                self.clock = clock
                self.origin = clock.now
                self.width = wide
                self.height = tall
                self.scale = scale
                self.settle = settle
                self.rate = rate
                self.position = .zero
            }
        }
    }

    extension Motion.Hosting.Live {
        public func frame(_ change: (Ordinal) -> Void = { _ in }) async throws(Error) -> Raster<Pixel.BGRA> {
            guard !closed else { throw .closed }
            await Motion.Hosting.Window.kept.turn()
            defer { Motion.Hosting.Window.kept.done() }
            let frame = position
            let next = frame.successor.saturating()
            do throws(Clock.Interposed.Error) {
                try clock.advance(to: Integer(Int(clamping: Cardinal(next))), at: rate, from: origin)
            } catch {
                throw .clock(error)
            }
            window.contentView?.layer?.timeOffset = Double(rate.start(of: Integer(Int(clamping: Cardinal(next)))))
            Motion.Hosting.Window.count += 1
            let number = Motion.Hosting.Window.count
            change(frame)
            fence.number = number
            draw()
            await Thread::Thread.Timeout.pause(settle, measured: .kernel)
            draw()
            let picture = try await capture(frame, number: number)
            position = next
            return picture
        }

        func draw() {
            window.contentView?.needsLayout = true
            window.contentView?.layoutSubtreeIfNeeded()
            window.contentView?.display()
            CATransaction.flush()
        }

        public func close() {
            closed = true
            window.close()
        }
    }

    extension Motion.Hosting.Live {
        func capture(_ frame: Ordinal, number: Int) async throws(Error) -> Raster<Pixel.BGRA> {
            var refused = "it never showed its fence"
            let (screen, limit) = (screen, Motion.Hosting.Window.limit)
            let (wide, tall) = (width, height + scale)
            return try await Self.settled(frame, number: number, width: width, height: height, scale: scale, between: .milliseconds(50)) { () async throws(Error) -> CGImage? in
                let asked = await Thread::Thread.Timeout.answer(within: limit, measured: .kernel) { @MainActor in await screen.image(width: wide, height: tall) }
                switch asked {
                case .success(let image)?:
                    return image

                case .failure(let failure)?:
                    refused = failure.reason
                    return nil

                case nil:
                    throw .capture(frame: frame, "a capture did not return within \(limit)")
                }
            } reason: {
                refused
            }
        }

        static func settled(
            _ frame: Ordinal,
            number: Int,
            width: Int,
            height: Int,
            scale: Int,
            between: Swift.Duration,
            shot: () async throws(Error) -> CGImage?,
            reason: () -> Swift.String
        ) async throws(Error) -> Raster<Pixel.BGRA> {
            var fenced = false
            var attempt = 0
            while attempt < 40 {
                attempt += 1
                if let first = try await shot(), shows(first, number: number, width: width, height: height, scale: scale) {
                    fenced = true
                    if let second = try await shot(), bytes(first) == bytes(second),
                        let raster = Raster<Pixel.BGRA>(image: first), let picture = Motion.Hosting.Window.picture(raster, rows: Cardinal(UInt(height)))
                    {
                        return picture
                    }
                }
                await Thread::Thread.Timeout.pause(between, measured: .kernel)
            }
            throw fenced ? .unsettled(frame: frame) : .capture(frame: frame, reason())
        }

        static func bytes(_ image: CGImage) -> CFData? { image.dataProvider?.data }

        static func shows(_ image: CGImage, number: Int, width: Int, height: Int, scale: Int) -> Bool {
            guard image.bitsPerPixel == 32, image.width == width, image.height == height + scale, let data = Self.bytes(image) else { return false }
            let row = (height + scale / 2) * image.bytesPerRow
            let cell = Double(width) / 16
            let digits = Motion.Hosting.Window.digits(number)
            guard CFDataGetLength(data) >= row + width * 4, let base = unsafe CFDataGetBytePtr(data) else { return false }
            return (0..<16).allSatisfy { index in
                let probe = row + Int((Double(index) + 0.5) * cell) * 4
                return unsafe Motion.Hosting.Window.digit(red: base[probe + 2], green: base[probe + 1], blue: base[probe]) == digits[index]
            }
        }
    }

    extension Motion.Hosting.Live {
        public func take(_ count: Cardinal, _ change: (Ordinal) -> Void = { _ in }) async throws(Error) -> Motion.Take {
            var rasters: [Raster<Pixel.BGRA>] = []
            for _ in 0..<Int(clamping: count) {
                rasters.append(try await frame(change))
            }
            do throws(Motion.Take.Error) {
                return try Motion.Take(rasters, rate: rate)
            } catch {
                preconditionFailure("every frame of a host is captured at its one size")
            }
        }
    }
#endif

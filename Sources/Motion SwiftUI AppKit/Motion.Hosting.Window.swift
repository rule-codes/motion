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
        static var count = 0

        static var limit: Swift.Duration = .seconds(10)

        static let kept = Kept()
    }

    extension Motion.Hosting.Window {
        public static func forget() {
            kept.forget()
        }

        public static func raster(_ view: some SwiftUI.View, width: Cardinal, height: Cardinal) async -> Raster<Pixel.BGRA>? {
            await kept.raster(view, width: width, height: height)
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

#if Window && canImport(ScreenCaptureKit)
    package import Motion
    package import ScreenCaptureKit

    extension Motion.Hosting {
        /// One window as ScreenCaptureKit captures it: found by its number among the windows that can be
        /// captured, and captured at a size in pixels, as 8-bit BGRA in sRGB, without the cursor or a shadow.
        /// Its calls have no limit of their own: a host keeps one on each.
        @MainActor package struct Capture {
            let filter: SCContentFilter
        }
    }

    extension Motion.Hosting.Capture {
        /// The window numbered `number`, or a failure when ScreenCaptureKit refused or the window is not among
        /// the windows that can be captured.
        package static func window(_ number: Int) async -> Result<Self, Failure> {
            let content: SCShareableContent
            // swift-linter:disable:next do throws for typed catch
            // REASON: SCShareableContent throws untyped; its error becomes the failure's reason.
            do {
                content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            } catch {
                return .failure(Failure(reason: "\(error)"))
            }
            guard let shared = content.windows.first(where: { Int($0.windowID) == number }) else {
                return .failure(Failure(reason: "it is not among the windows that can be captured"))
            }
            return .success(Self(filter: SCContentFilter(desktopIndependentWindow: shared)))
        }

        /// A capture of the window `width` by `height` pixels, or a failure with ScreenCaptureKit's reason.
        package func image(width: Int, height: Int) async -> Result<CGImage, Failure> {
            let config = SCStreamConfiguration()
            config.width = width
            config.height = height
            config.showsCursor = false
            config.ignoreShadowsSingleWindow = true
            config.pixelFormat = kCVPixelFormatType_32BGRA
            unsafe config.colorSpaceName = CGColorSpace.sRGB
            // swift-linter:disable:next do throws for typed catch
            // REASON: SCScreenshotManager.captureImage throws untyped; its error becomes the failure's reason.
            do {
                return .success(try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config))
            } catch {
                return .failure(Failure(reason: "\(error)"))
            }
        }
    }
#endif

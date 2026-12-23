#if Window && canImport(ScreenCaptureKit)
    package import Motion
    package import ScreenCaptureKit

    extension Motion.Hosting {
        @MainActor package struct Capture {
            let filter: SCContentFilter
        }
    }

    extension Motion.Hosting.Capture {
        package static func window(_ number: Int) async -> Result<Self, Failure> {
            let content: SCShareableContent
            do throws(any Swift.Error) {
                content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            } catch {
                return .failure(Failure(reason: "\(error)"))
            }
            guard let shared = content.windows.first(where: { Int($0.windowID) == number }) else {
                return .failure(Failure(reason: "it is not among the windows that can be captured"))
            }
            return .success(Self(filter: SCContentFilter(desktopIndependentWindow: shared)))
        }

        package func image(width: Int, height: Int) async -> Result<CGImage, Failure> {
            let config = SCStreamConfiguration()
            config.width = width
            config.height = height
            config.showsCursor = false
            config.ignoreShadowsSingleWindow = true
            config.pixelFormat = kCVPixelFormatType_32BGRA
            unsafe config.colorSpaceName = CGColorSpace.sRGB
            do throws(any Swift.Error) {
                return .success(try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config))
            } catch {
                return .failure(Failure(reason: "\(error)"))
            }
        }
    }
#endif

#if Encoding && canImport(AVFoundation)
    public import Motion

    extension Motion.Encoding {
        public enum Preset: Swift.String, Sendable, Hashable, CaseIterable {
            case height540 = "540"

            case height720 = "720"

            case height1080 = "1080"
        }
    }

    extension Motion.Encoding.Preset {
        var box: (width: Int, height: Int) {
            switch self {
            case .height540: (960, 540)

            case .height720: (1280, 720)

            case .height1080: (1920, 1080)
            }
        }

        func fit(width: Cardinal, height: Cardinal) -> (width: Cardinal, height: Cardinal) {
            let (wide, tall) = (Int(clamping: width), Int(clamping: height))
            let (across, down) = box
            var fitted = (wide, tall)
            if wide > across || tall > down {
                fitted = wide * down >= tall * across ? (across, tall * across / Swift.max(wide, 1)) : (wide * down / Swift.max(tall, 1), down)
            }
            let floor: Int = Int(clamping: Motion.Encoding.side)
            let wider: UInt = UInt(Swift.max(Motion.Encoding.even(fitted.0), floor))
            let taller: UInt = UInt(Swift.max(Motion.Encoding.even(fitted.1), floor))
            return (Cardinal(wider), Cardinal(taller))
        }
    }
#endif

public import Level
public import Ordinal

extension Motion.Render.Comparison {
    public struct Lowest: Hashable, Sendable {
        public var frame: Ordinal
        public var psnr: Level.Power.Value<Double>

        public init(frame: Ordinal, psnr: Level.Power.Value<Double>) {
            self.frame = frame
            self.psnr = psnr
        }
    }
}

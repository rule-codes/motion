public import Level
public import Ordinal

extension Motion.Render {
    public enum Verdict: Hashable, Sendable {
        case deterministic
        /// The frame rendered twice as two different pictures, and the PSNR between them, a power level.
        case varies(frame: Ordinal, psnr: Level.Power.Value<Double>)
        /// The frame rendered twice at different sizes, so no PSNR compares the two.
        case resized(frame: Ordinal)
    }
}

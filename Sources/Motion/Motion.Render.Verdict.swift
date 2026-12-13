public import Level
public import Ordinal

extension Motion.Render {
    public enum Verdict: Hashable, Sendable {
        case deterministic
        case varies(frame: Ordinal, psnr: Level.Power.Value<Double>)
        case resized(frame: Ordinal)
    }
}

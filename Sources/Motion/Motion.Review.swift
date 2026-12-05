public import Cardinal
import Sample

extension Motion {
    /// What a finished movie is checked for before it is sent: a frame of every scene, strips across every cut, the
    /// frames whose motion jumps, and the mix's loudness, peak, length, cues and ducking.
    public enum Review {}
}

extension Motion.Review {
    /// The side of a square tile a frame's change is measured over, in pixels: small enough that a hand or a lantern
    /// that jumps moves most of a tile.
    public static let tile: Cardinal = 48
}

extension Motion.Review {
    /// The frames whose change from the frame before stands out from the change around them: a change above `least`,
    /// and more than `spread` median absolute deviations above the median change of the frames within `window` on
    /// either side. Frames at `cuts`, where a new shot starts, are neither flagged nor counted around others.
    public static func flags(
        _ changes: [Change],
        cuts: Set<Int>,
        window: Cardinal = 15,
        spread: Double = 6,
        least: Double = 0.02
    ) -> [Int] {
        let window = Int(bitPattern: window)
        guard changes.count > 2 else { return [] }
        return changes.indices.filter { frame in
            guard frame > 0, !cuts.contains(frame), changes[frame].amount > least else { return false }
            let around = (Swift.max(frame - window, 1)...Swift.min(frame + window, changes.endIndex - 1))
                .filter { $0 != frame && !cuts.contains($0) }
                .map { changes[$0].amount }
            let batch = Sample.Batch(around)
            guard let median = batch.median, let deviation = batch.deviation(.medianAbsolute) else { return true }
            return changes[frame].amount > median + spread * Swift.max(deviation, least / 4)
        }
    }
}

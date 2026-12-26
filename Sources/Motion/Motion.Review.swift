public import Cardinal
import Pixel
import Raster
import Sample

extension Motion {
    public enum Review {}
}

extension Motion.Review {
    public static let tile: Cardinal = 48
}

extension Motion.Review {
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

extension Motion.Review {
    public static func changes(of take: Motion.Take, tile: Cardinal = Motion.Review.tile) throws(Motion.Take.Error) -> [Change] {
        var changes: [Change] = []
        changes.reserveCapacity(take.frames.count)
        var previous: Raster<Pixel.BGRA>?
        for frame in take.frames {
            let raster = try frame.raster()
            changes.append(previous.map { Change(from: $0, to: raster, tile: tile) } ?? Change(amount: 0))
            previous = raster
        }
        return changes
    }
}

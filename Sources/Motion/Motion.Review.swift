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
        let reach = Swift.min(Int(clamping: window), changes.count)
        guard changes.count > 2 else { return [] }
        return changes.enumerated().compactMap { frame, change in
            guard frame > 0, !cuts.contains(frame), change.amount > least else { return nil }
            let near = changes.prefix(Swift.max(frame &+ reach &+ 1, 0)).dropFirst(Swift.max(frame &- reach, 1))
            let around = zip(near.indices, near).compactMap { place, other in place != frame && !cuts.contains(place) ? other.amount : nil }
            let batch = Sample.Batch(around)
            guard let median = batch.median, let deviation = batch.deviation(.medianAbsolute) else { return frame }
            return change.amount > median + spread * Swift.max(deviation, least / 4) ? frame : nil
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

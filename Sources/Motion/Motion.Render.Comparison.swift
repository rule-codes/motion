import Level
public import Pixel
public import Raster
import Raster_Pixel

extension Motion.Render {
    public struct Comparison: Hashable, Sendable {
        public var frames: Cardinal
        public var identical: Cardinal
        public var lowest: Lowest?
        public var resized: [Ordinal]
        public var unmatched: Cardinal

        public init(_ first: some Swift.Sequence<Raster<Pixel.BGRA>>, _ second: some Swift.Sequence<Raster<Pixel.BGRA>>) {
            self.init(frames: .zero, identical: .zero, lowest: nil, resized: [], unmatched: .zero)
            var (mine, theirs) = (first.makeIterator(), second.makeIterator())
            var frame = Ordinal.zero
            while true {
                switch (mine.next(), theirs.next()) {
                case (let one?, let other?):
                    frames = frames.add.saturating(.one)
                    if one == other {
                        identical = identical.add.saturating(.one)
                    } else if let psnr = one.psnr(against: other) {
                        if psnr < lowest?.psnr.underlying ?? .infinity { lowest = Lowest(frame: frame, psnr: Level.Power.amount(psnr)) }
                    } else {
                        resized.append(frame)
                    }
                    frame = frame.successor.saturating()

                case (.some, nil), (nil, .some):
                    unmatched = unmatched.add.saturating(.one)

                case (nil, nil):
                    return
                }
            }
        }

        init(frames: Cardinal, identical: Cardinal, lowest: Lowest?, resized: [Ordinal], unmatched: Cardinal) {
            self.frames = frames
            self.identical = identical
            self.lowest = lowest
            self.resized = resized
            self.unmatched = unmatched
        }
    }
}

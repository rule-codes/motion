public import Cardinal
public import Pixel
public import Raster

extension Motion.Review {
    /// The change from one frame to the next where it is largest: the mean difference of the colour channels over
    /// the tile that changed most, from 0 for none to 1 for every channel from black to full, and that tile's place.
    public struct Change: Sendable, Hashable {
        public var amount: Double
        public var column: Int
        public var row: Int

        public init(amount: Double, column: Ordinal = 0, row: Ordinal = 0) {
            self.amount = amount
            self.column = Int(bitPattern: column)
            self.row = Int(bitPattern: row)
        }
    }
}

extension Motion.Review.Change {
    /// The change from `before` to `after` in the tile that changed most, or none for frames of different sizes.
    public init(from before: Raster<Pixel.BGRA>, to after: Raster<Pixel.BGRA>, tile: Cardinal = Motion.Review.tile) {
        let tiles = before.means(against: after, tile: tile) { (a: Pixel.BGRA, b: Pixel.BGRA) -> Double in
            let red = abs(Int(a.red) - Int(b.red))
            let green = abs(Int(a.green) - Int(b.green))
            let blue = abs(Int(a.blue) - Int(b.blue))
            return Double(red + green + blue) / (3 * 255)
        }
        guard let tiles, let largest = tiles.pixels.indices.max(by: { tiles.pixels[$0] < tiles.pixels[$1] }) else {
            self.init(amount: 0)
            return
        }
        let across = Int(bitPattern: tiles.width)
        self.init(amount: tiles.pixels[largest], column: Ordinal(UInt(largest % across)), row: Ordinal(UInt(largest / across)))
    }
}

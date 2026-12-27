import Motion
import Raster
import Testing

@Suite struct `Review Tests` {
    static func frame(_ level: UInt8, spot: UInt8? = nil) -> Raster<Pixel.BGRA> {
        Raster(width: 96, height: 96) { x, y in
            let value = spot != nil && x < 48 && y < 48 ? spot! : level
            return Pixel.BGRA(blue: value, green: value, red: value, alpha: 255)!
        } ?? .empty
    }

    @Test func `a change is measured in the tile that changed most, so a small part counts`() {
        let change = Motion.Review.Change(from: Self.frame(0), to: Self.frame(0, spot: 255))
        #expect(change.amount == 1)
        #expect(change.column == 0 && change.row == 0)
        #expect(Motion.Review.Change(from: Self.frame(10), to: Self.frame(10)).amount == 0)
    }

    @Test func `a take has one change for each frame, the first of which is none`() throws {
        let take = try Motion.Take([Self.frame(0), Self.frame(0), Self.frame(0, spot: 255)], rate: .film)
        let changes = try Motion.Review.changes(of: take)
        #expect(changes.count == 3)
        #expect(changes[0].amount == 0)
        #expect(changes[1].amount == 0)
        #expect(changes[2].amount > 0)
    }

    @Test func `a one-frame jump amid even motion is flagged, and a cut is not`() {
        var changes = (0..<60).map { Motion.Review.Change(amount: 0.01 + 0.001 * Double($0 % 3)) }
        changes[20] = Motion.Review.Change(amount: 0.2)
        changes[40] = Motion.Review.Change(amount: 0.5)
        #expect(Motion.Review.flags(changes, cuts: [40]) == [20])
    }

    @Test func `even motion and stillness are never flagged`() {
        #expect(Motion.Review.flags((0..<60).map { _ in Motion.Review.Change(amount: 0.03) }, cuts: []) == [])
        #expect(Motion.Review.flags((0..<60).map { _ in Motion.Review.Change(amount: 0) }, cuts: []) == [])
    }
}

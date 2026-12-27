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

    @Test func `frames of different sizes have no measured change`() {
        #expect(Motion.Review.Change(from: Self.frame(0), to: .empty) == Motion.Review.Change(amount: 0))
    }

    @Test func `a take of two frames has nothing to compare a jump with, and three do`() {
        let jump = [0, 0.5, 0].map { Motion.Review.Change(amount: $0) }
        #expect(Motion.Review.flags(Array(jump.prefix(2)), cuts: []) == [])
        #expect(Motion.Review.flags(jump, cuts: []) == [1])
    }

    @Test func `a frame whose neighbours are all cuts is flagged when it changes, and only above the least`() {
        let changes = [0, 0.5, 0.9].map { Motion.Review.Change(amount: $0) }
        #expect(Motion.Review.flags(changes, cuts: [2]) == [1])
        #expect(Motion.Review.flags(changes, cuts: [2], least: 0.5) == [])
    }

    @Test func `a window wider than the take is the whole take`() {
        let changes = (0..<9).map { Motion.Review.Change(amount: $0 == 4 ? 0.9 : 0.1) }
        for window: Cardinal in [8, 9, Cardinal(UInt(Int.max)), Cardinal(UInt.max)] {
            #expect(Motion.Review.flags(changes, cuts: [], window: window) == [4])
        }
    }

    @Test func `a frame is flagged by the frames of its window alone`() {
        var state: UInt64 = 7
        let changes = (0..<40).map { _ -> Motion.Review.Change in
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Motion.Review.Change(amount: Double((state >> 33) % 1000) / 1000)
        }
        for window in [1, 2, 7, 38, 39, 40] {
            let flags = Motion.Review.flags(changes, cuts: [], window: Cardinal(UInt(window)), spread: 1)
            let alone = (1..<40).filter { frame in
                let first = max(frame - window, 1) - 1
                let near = Array(changes[first...min(frame + window, 39)])
                return Motion.Review.flags(near, cuts: [], window: 40, spread: 1).contains(frame - first)
            }
            #expect(!flags.isEmpty && flags == alone)
        }
    }
}

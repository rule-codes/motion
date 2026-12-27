import Motion
import Testing

@Suite struct `Motion.Format Tests` {
    @Test func `a format is the size and rate it is given, at thirty frames a second unless told otherwise`() {
        let format = Motion.Format(width: 640, height: 360, rate: .film)
        #expect(format.width == 640 && format.height == 360 && format.rate == .film)
        #expect(Motion.Format(width: 640, height: 360).rate == .thirty)
        #expect(Motion.Format.portrait.width == 1080 && Motion.Format.portrait.height == 1350)
    }
}

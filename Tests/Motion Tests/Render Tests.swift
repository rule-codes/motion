import Level
import Motion
import Testing

@Suite struct `Render Tests` {
    final class Memory { var count = 0 }

    static func pixel(_ red: UInt8) throws(Pixel.BGRA.Error) -> Raster<Pixel.BGRA> {
        try Raster<Pixel.BGRA>(width: 1, height: 1, bytes: [red, 0, 0, 255])
    }

    static func shades() throws(Pixel.BGRA.Error) -> [Raster<Pixel.BGRA>] {
        try (UInt8(0)...9).map { red throws(Pixel.BGRA.Error) in try pixel(red) }
    }

    @Test func `the render contract catches a renderer that remembers the previous frame`() throws {
        let shades = try Self.shades()
        let memory = Memory()
        let honest = Motion.Render.check(first: 3) { frame in shades[Int(bitPattern: frame)] }
        let remembering = Motion.Render.check(first: 3) { _ in
            memory.count += 1
            return shades[memory.count]
        }
        #expect(honest == .deterministic)
        let psnr = try #require(shades[1].psnr(against: shades[2]))
        #expect(remembering == .varies(frame: 0, psnr: Level.Power.amount(psnr)))
    }

    @Test func `the render contract reports a frame whose size changes between renders`() throws {
        let shades = try Self.shades()
        let memory = Memory()
        let resizing = Motion.Render.check(first: 3) { _ in
            memory.count += 1
            return memory.count == 1 ? shades[0] : .empty
        }
        #expect(resizing == .resized(frame: 0))
    }

    @Test func `the check asks for exactly the frames it is given, each twice, and names the one that varies`() throws {
        let shades = try Self.shades()
        let memory = Memory()
        var asked: [Ordinal] = []
        let verdict = Motion.Render.check([4, 7, 9]) { frame in
            asked.append(frame)
            memory.count += frame == 7 ? 1 : 0
            return shades[memory.count]
        }
        #expect(asked == [4, 4, 7, 7])
        let psnr = try #require(shades[1].psnr(against: shades[2]))
        #expect(verdict == .varies(frame: 7, psnr: Level.Power.amount(psnr)))
        var counted: [Ordinal] = []
        let steady = Motion.Render.check(first: 3) { frame in
            counted.append(frame)
            return shades[0]
        }
        #expect(steady == .deterministic)
        #expect(counted == [0, 0, 1, 1, 2, 2])
    }

    @Test func `two renders compare frame by frame: the same pictures, the lowest PSNR and where, sizes that changed, frames left over`() throws {
        let shades = try Self.shades()
        let wide = try Raster<Pixel.BGRA>(width: 2, height: 1, repeating: shades[0].pixels[0])
        let same = Motion.Render.Comparison(shades[0...3], shades[0...3])
        #expect(same.frames == 4 && same.identical == 4 && same.lowest == nil && same.resized.isEmpty && same.unmatched == 0)
        let comparison = Motion.Render.Comparison([shades[0], shades[1], shades[2], wide, shades[4], shades[5]], [shades[0], shades[2], shades[9], shades[3], shades[5]])
        let far = try #require(shades[2].psnr(against: shades[9]))
        let near = try #require(shades[1].psnr(against: shades[2]))
        #expect(far < near)
        #expect(comparison.frames == 5)
        #expect(comparison.identical == 1)
        #expect(comparison.lowest == Motion.Render.Comparison.Lowest(frame: 2, psnr: Level.Power.amount(far)))
        #expect(comparison.resized == [3])
        #expect(comparison.unmatched == 1)
        let tied = Motion.Render.Comparison([shades[0], shades[1], shades[1]], [shades[0], shades[2], shades[2]])
        #expect(tied.lowest == Motion.Render.Comparison.Lowest(frame: 1, psnr: Level.Power.amount(near)))
        #expect(Motion.Render.Comparison([], shades[0...2]).unmatched == 3)
    }

    @Test func `frames that render the same twice are deterministic, and so are none`() throws {
        let shades = try Self.shades()
        #expect(Motion.Render.check([2, 5]) { frame in shades[Int(bitPattern: frame)] } == .deterministic)
        #expect(Motion.Render.check([]) { _ in shades[0] } == .deterministic)
    }
}

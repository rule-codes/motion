import Level
public import Pixel
public import Raster
import Raster_Pixel

extension Motion {
    public enum Render {}
}

extension Motion.Render {
    public static func check(_ frames: some Swift.Sequence<Ordinal>, render: (Ordinal) -> Raster<Pixel.BGRA>) -> Verdict {
        for frame in frames {
            if let verdict = differing(frame, render: render) { return verdict }
        }
        return .deterministic
    }

    static func differing(_ frame: Ordinal, render: (Ordinal) -> Raster<Pixel.BGRA>) -> Verdict? {
        let (first, second) = (render(frame), render(frame))
        guard first != second else { return nil }
        guard let psnr = first.psnr(against: second) else { return .resized(frame: frame) }
        return .varies(frame: frame, psnr: Level.Power.amount(psnr))
    }

    public static func check(first count: Cardinal, render: (Ordinal) -> Raster<Pixel.BGRA>) -> Verdict {
        var frame = Ordinal.zero
        while frame < Ordinal(count) {
            if let verdict = differing(frame, render: render) { return verdict }
            frame = frame.successor.saturating()
        }
        return .deterministic
    }
}

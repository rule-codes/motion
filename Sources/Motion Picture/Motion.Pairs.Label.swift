#if Picture
    public import Byte
    import Formatter
    public import Motion
    public import Picture

    extension Motion.Pairs {
        public struct Label: Sendable, Hashable {
            public var font: [Byte]

            public var size: Double

            public var color: Picture::Picture.Color

            public init(font: [Byte], size: Double = 16, color: Picture::Picture.Color = .white) {
                self.font = font
                self.size = size
                self.color = color
            }
        }
    }

    extension Motion.Pairs.Label {
        var height: Cardinal {
            UInt(exactly: (size * 1.25).rounded(.up)).map { Cardinal($0) } ?? .max
        }

        func picture(of instant: Rational) throws(Motion.Pairs.Error) -> Picture::Picture {
            let set: Typesetting.Text
            do throws(Typesetting.Error) {
                set = try Typesetting.Text(Formatter.Number(fractionDigits: 2).format(Swift.max(instant, .zero)) + " s", bytes: font, size: size)
            } catch {
                throw .label(error)
            }
            let inset = size / 8
            return Picture::Picture([set.placed(.init(.solid(color)), at: .init([inset, inset + set.ascent]))])
        }
    }
#endif

#if Picture
    public import Byte
    import Formatter
    public import Motion
    public import Picture

    extension Motion.Pairs {
        /// How a pair's instant is written above it: in a font the caller gives, at a size, in a colour, through
        /// swift-picture's `Typesetting.Text`. This package bundles no font.
        public struct Label: Sendable, Hashable {
            /// The bytes of a TrueType or OpenType font file.
            public var font: [Byte]

            /// The text's size in pixels: an em.
            public var size: Double

            /// The text's colour.
            public var color: Picture::Picture.Color

            public init(font: [Byte], size: Double = 16, color: Picture::Picture.Color = .white) {
                self.font = font
                self.size = size
                self.color = color
            }
        }
    }

    extension Motion.Pairs.Label {
        /// The height of a label's row: the size and a quarter, rounded up.
        var height: Cardinal {
            Cardinal(UInt(Swift.max((size * 1.25).rounded(.up), 0)))
        }

        /// The label of an instant: its text set in the font, its first baseline an eighth of the size below the
        /// row's top plus the font's ascent, starting an eighth of the size from the left.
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

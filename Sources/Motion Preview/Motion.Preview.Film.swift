#if Formatter
    import Formatter
    public import Motion

    extension Motion.Preview {
        public struct Film: Sendable {
            public let width: Cardinal
            public let height: Cardinal
            public let rate: Rate
            public let frames: Cardinal
            public let frame: @Sendable (Ordinal) async -> Raster<Pixel.BGRA>?
            public let marks: [Mark]
            public let attention: Ordinal?

            public init(
                width: Cardinal,
                height: Cardinal,
                rate: Rate,
                frames: Cardinal,
                marks: [Mark] = [],
                attention: Ordinal? = nil,
                frame: @escaping @Sendable (Ordinal) async -> Raster<Pixel.BGRA>?
            ) {
                self.width = width
                self.height = height
                self.rate = rate
                self.frames = frames
                self.frame = frame
                self.marks = marks.enumerated().sorted { $0.element.first == $1.element.first ? $0.offset < $1.offset : $0.element.first < $1.element.first }.map(\.element)
                self.attention = attention
            }
        }
    }

    extension Motion.Preview.Film {
        public var last: Ordinal {
            Ordinal(frames.subtract.saturating(.one))
        }

        public func clamped(_ position: Ordinal) -> Ordinal {
            Swift.min(position, last)
        }

        public func landing(from position: Ordinal) -> Ordinal {
            clamped(attention ?? position)
        }

        public func shown(after elapsed: Duration, from origin: Ordinal) -> Ordinal {
            shown(after: Integer(elapsed.attoseconds), from: origin)
        }

        func shown(after attoseconds: Integer, from origin: Ordinal) -> Ordinal {
            let elapsed = Rational(Swift.max(attoseconds, .zero)) * Self.attosecond
            let index = Integer(UInt64(origin)) + rate.index(at: elapsed)
            do throws(Integer.Error) {
                return Ordinal(try index.quotientAndRemainder(flooredBy: UInt(frames)).remainder)
            } catch {
                return .zero
            }
        }

        public func mark(of position: Ordinal) -> Mark? {
            marks.last { $0.first <= position }
        }

        public func mark(before position: Ordinal) -> Ordinal? {
            marks.last { $0.first < position }?.first
        }

        public func mark(after position: Ordinal) -> Ordinal? {
            marks.first { $0.first > position && $0.first < frames }?.first
        }

        public func cells(across width: Double) -> [Cell] {
            let shown = marks.filter { $0.first < frames }
            return shown.enumerated().compactMap { index, mark in
                let start = mark.first
                let end = shown.dropFirst(Swift.max(index &+ 1, 0)).first?.first ?? Ordinal(frames)
                guard end > start else { return nil }
                return Cell(mark: mark, x: share(start, of: width), width: share(end, of: width) - share(start, of: width))
            }
        }

        public func x(of position: Ordinal, across width: Double) -> Double {
            frames == .zero ? 0 : (Self.count(clamped(position)) + 0.5) * width / Self.count(Ordinal(frames))
        }

        public func position(at x: Double, across width: Double) -> Ordinal {
            guard width > 0, !x.isNaN else { return .zero }
            let index = (Swift.max(x, 0) * Self.count(Ordinal(frames)) / width).rounded(.down)
            return UInt(exactly: index).map { clamped(Ordinal($0)) } ?? last
        }

        public func readout(at position: Ordinal) -> String {
            let place = String(UInt64(position)) + "/" + String(UInt64(Ordinal(frames)))
            let time = Formatter.Number(fractionDigits: 2).format(rate.start(of: Integer(UInt64(position)))) + " s"
            return [mark(of: position)?.name, place, time].compactMap(\.self).joined(separator: " · ")
        }

        func share(_ position: Ordinal, of width: Double) -> Double {
            Self.count(position) * width / Self.count(Ordinal(frames))
        }

        static let attosecond = Rational(seconds: Duration(secondsComponent: 0, attosecondsComponent: 1))

        static func count(_ position: Ordinal) -> Double {
            Double(UInt64(position))
        }
    }
#endif

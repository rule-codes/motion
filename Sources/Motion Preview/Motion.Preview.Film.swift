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
            guard frames != .zero else { return .zero }
            let index = Integer(Int(bitPattern: origin)) + rate.index(at: Rational(seconds: Swift.max(elapsed, .zero)))
            do throws(Integer.Error) {
                let looped = try index.quotientAndRemainder(dividingBy: Integer(Int(bitPattern: frames))).remainder
                return Ordinal(exactly: looped.exactly(Int.self) ?? 0) ?? .zero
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
            return shown.indices.compactMap { index in
                let start = shown[index].first
                let end = index + 1 < shown.count ? shown[index + 1].first : Ordinal(frames)
                guard end > start else { return nil }
                return Cell(mark: shown[index], x: share(start, of: width), width: share(end, of: width) - share(start, of: width))
            }
        }

        public func x(of position: Ordinal, across width: Double) -> Double {
            frames == .zero ? 0 : (Self.count(clamped(position)) + 0.5) * width / Self.count(Ordinal(frames))
        }

        public func position(at x: Double, across width: Double) -> Ordinal {
            guard frames != .zero, width > 0 else { return .zero }
            let index = (x * Self.count(Ordinal(frames)) / width).rounded(.down)
            return clamped(Ordinal(exactly: Int(Swift.min(Swift.max(index, 0), Self.count(last)))) ?? .zero)
        }

        public func readout(at position: Ordinal) -> String {
            let place = String(Int(bitPattern: position)) + "/" + String(Int(bitPattern: frames))
            let time = Formatter.Number(fractionDigits: 2).format(Swift.max(rate.start(of: Integer(Int(bitPattern: position))), .zero)) + " s"
            return [mark(of: position)?.name, place, time].compactMap(\.self).joined(separator: " · ")
        }

        func share(_ position: Ordinal, of width: Double) -> Double {
            Self.count(position) * width / Self.count(Ordinal(frames))
        }

        static func count(_ position: Ordinal) -> Double {
            Double(Int(bitPattern: position))
        }
    }
#endif

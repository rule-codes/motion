#if Formatter
    public import Motion

    extension Motion.Preview {
        public struct Player: Sendable {
            public private(set) var film: Film
            public private(set) var origin: Ordinal
            public private(set) var began: Duration?

            public init(film: Film, at now: Duration) {
                self.film = film
                self.origin = film.landing(from: .zero)
                self.began = now
            }
        }
    }

    extension Motion.Preview.Player {
        public var playing: Bool { began != nil }

        public func position(at now: Duration) -> Ordinal {
            guard let began else { return film.clamped(origin) }
            return film.shown(after: Integer(now.attoseconds) - Integer(began.attoseconds), from: origin)
        }

        public mutating func toggle(at now: Duration) {
            if playing {
                origin = position(at: now)
                began = nil
            } else {
                began = now
            }
        }

        public mutating func forward(at now: Duration) {
            let here = position(at: now)
            began = nil
            let next = here.successor.saturating()
            origin = next < film.frames ? next : .zero
        }

        public mutating func back(at now: Duration) {
            let here = position(at: now)
            began = nil
            origin = here == .zero ? film.last : here.predecessor.saturating()
        }

        public mutating func previous(at now: Duration) {
            guard let mark = film.mark(before: position(at: now)) else { return }
            seek(to: mark, at: now)
        }

        public mutating func next(at now: Duration) {
            guard let mark = film.mark(after: position(at: now)) else { return }
            seek(to: mark, at: now)
        }

        public mutating func seek(to position: Ordinal, at now: Duration) {
            origin = film.clamped(position)
            if playing { began = now }
        }

        public mutating func replace(with film: Motion.Preview.Film, at now: Duration) {
            let here = position(at: now)
            self.film = film
            origin = film.landing(from: here)
            if playing { began = now }
        }
    }
#endif

#if Encoding && canImport(AVFoundation)
    public import Motion
    public import Path
    public import Signal

    extension Motion.Encoding {
        public struct Cue: Sendable, Hashable {
            public var sound: Path

            public var offset: Rational

            public var entry: Rational

            public var gain: Signal<Float>.Gain

            public var rise: Rational

            public var fall: Rational

            public init(
                _ sound: Path,
                offset: Rational = .zero,
                at entry: Rational = .zero,
                gain: Signal<Float>.Gain = .unity,
                rise: Rational = .zero,
                fall: Rational = .zero
            ) {
                self.sound = sound
                self.offset = offset
                self.entry = entry
                self.gain = gain
                self.rise = rise
                self.fall = fall
            }
        }
    }
#endif

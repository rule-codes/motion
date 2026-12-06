#if Encoding && canImport(AVFoundation)
    public import ITU_T_H_273
    public import Motion

    extension Motion.Encoding {
        public enum Error: Swift.Error, Sendable, Hashable {
            /// AVFoundation cannot tag this signal.
            case signal(ITU.T.H.`273`.Signal)
            /// The raster for the frame at this position was missing or of another size.
            case frame(Ordinal)
            /// The rate's numerator or denominator, in lowest terms, does not fit an MP4 timescale.
            case rate(Rate)
            /// The width, height or bit rate is more than AVFoundation can be told, or a side is shorter than
            /// `Motion.Encoding.side`.
            case size(width: Cardinal, height: Cardinal, bits: Cardinal)
            /// This many frames end later than the movie's timescale can say.
            case length(Cardinal)
            /// The movie could not be written.
            case writer(String)
            /// The movie could not be read back.
            case reader(String)
            /// An instant AVFoundation cannot be told exactly: its numerator or denominator does not fit a `CMTime`.
            case instant(Rational)
            /// AVFoundation did not answer a wait within `Motion.Encoding.Wait.limit`: the text names what was waited
            /// for and the limit.
            case unanswered(String)
            /// The cue at this position lays no sound under the picture: it enters at or after the picture's end,
            /// starts at or after its sound's end, or its sound has no audio.
            case cue(Ordinal)
            /// No movie within this many bytes could be made, even at the smallest size; the fewest bytes one was
            /// written in follow.
            case limit(Cardinal, fewest: Cardinal)
            /// The movie to be made smaller has this many sound tracks; a reduced movie keeps one at most.
            case sounds(Cardinal)
        }
    }
#endif

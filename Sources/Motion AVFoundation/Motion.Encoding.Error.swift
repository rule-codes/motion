#if Encoding && canImport(AVFoundation)
    public import ITU_T_H_273
    public import Motion
    public import Path

    extension Motion.Encoding {
        public enum Error: Swift.Error, Sendable, Hashable {
            case signal(ITU.T.H.`273`.Signal)
            case frame(Ordinal)
            case rate(Rate)
            case size(width: Cardinal, height: Cardinal, bits: Cardinal)
            case length(Cardinal)
            case writer(String)
            case reader(String)
            case instant(Rational)
            case unanswered(String)
            case cue(Ordinal)
            case limit(Cardinal, fewest: Cardinal)
            case sounds(Cardinal)
            indirect case scored(Motion.Encoding.Error, picture: Path)
        }
    }
#endif

#if Window && canImport(AppKit)
    public import Motion
    public import Clock_Interposed

    extension Motion.Hosting.Live {
        public enum Error: Swift.Error, Hashable, Sendable {
            case size(width: Cardinal, height: Cardinal)
            case clock(Clock.Interposed.Error)
            case window(String)
            case capture(frame: Ordinal, String)
            case unsettled(frame: Ordinal)
            case closed
        }
    }
#endif

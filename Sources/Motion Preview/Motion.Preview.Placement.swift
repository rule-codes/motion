#if Formatter
    public import Motion

    extension Motion.Preview {
        public enum Placement: Sendable, Hashable {
            case front
            case behind
        }
    }
#endif

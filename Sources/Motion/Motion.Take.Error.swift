extension Motion.Take {
    public enum Error: Swift.Error, Sendable, Hashable {
        case size(Ordinal)

        case rate

        case foreign

        case version(UInt32)

        case truncated

        case index

        case damaged(Ordinal)

        case unreadable(Swift.String)
    }
}

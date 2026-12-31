extension Motion.Take {
    public enum Error: Swift.Error, Hashable {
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

public import Raster

extension Motion.Scene {
    public struct Plan: Sendable {
        public let states: [State]
        public let shows: [Ordinal]
    }
}

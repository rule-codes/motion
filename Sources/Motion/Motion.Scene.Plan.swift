public import Raster

extension Motion.Scene {
    public struct Plan: Sendable {
        public let states: [State]
        public let shows: [Ordinal]
    }
}

extension Motion.Scene.Plan: Swift.Equatable where State: Swift.Equatable {}
extension Motion.Scene.Plan: Swift.Hashable where State: Swift.Hashable {}

#if Window && canImport(AppKit)
    import Observation

    extension Motion.Hosting.Live {
        @MainActor @Observable final class Fence {
            var number = 0
        }
    }
#endif

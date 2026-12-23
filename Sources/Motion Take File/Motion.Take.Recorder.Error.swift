#if FileSystem
    public import File_System
    public import Motion

    extension Motion.Take.Recorder {
        public enum Error: Swift.Error, Sendable {
            case take(Motion.Take.Error)

            case file(File.System.Write.Streaming.Error)

            case finished
        }
    }

    extension Motion.Take.Recorder.Error: Swift.Equatable {}
#endif

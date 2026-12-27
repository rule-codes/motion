#if FileSystem
    public import File_System
    public import Motion

    extension Motion.Take {
        public init(reading path: File.Path) throws(Error) {
            let length: Int64
            do throws(Kernel.File.Stats.Error) {
                length = try File.System.Stat.info(at: path).size.underlying
            } catch {
                throw .unreadable(Swift.String(describing: error))
            }
            try self.init(length: UInt64(clamping: length), reading: Self.reading(path))
        }

        @discardableResult
        public func write(to path: File.Path) throws(Recorder.Error) -> Motion.Take {
            let recorder = try Recorder(to: path, rate: rate)
            for frame in frames {
                try recorder.append(frame)
            }
            return try recorder.finish()
        }

        static func reading(_ path: File.Path) -> @Sendable (UInt64, Int) throws(Error) -> [Byte] {
            { (offset: UInt64, count: Int) throws(Error) -> [Byte] in
                do throws(File.System.Read.Range.Error) {
                    return try File.System.Read.Range.bytes(at: path, from: Kernel.File.Offset(Int64(clamping: offset)), count: Kernel.File.Size(Int64(clamping: count)))
                } catch {
                    throw .unreadable(Swift.String(describing: error))
                }
            }
        }
    }
#endif

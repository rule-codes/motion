#if FileSystem
    public import File_System
    public import Motion

    extension Motion.Take {
        public final class Recorder {
            public let path: File.Path

            var writer: Motion.Take.Writer
            let context: File.System.Write.Streaming.Context
            var open = true

            public init(to path: File.Path, rate: Rate) throws(Error) {
                do throws(Motion.Take.Error) {
                    self.writer = try Motion.Take.Writer(rate: rate)
                } catch {
                    throw .take(error)
                }
                do throws(File.System.Write.Streaming.Error) {
                    self.context = try File.System.Write.Streaming.open(path: path, options: .init())
                } catch {
                    throw .file(error)
                }
                self.path = path
            }

            deinit {
                if open {
                    File.System.Write.Streaming.cleanup(context)
                }
            }
        }
    }

    extension Motion.Take.Recorder {
        public var count: Int { writer.count }

        public func append(_ frame: Motion.Take.Frame) throws(Error) {
            guard open else { throw .finished }
            let bytes: [Byte]
            do throws(Motion.Take.Error) {
                bytes = try writer.append(frame)
            } catch {
                throw .take(error)
            }
            guard !bytes.isEmpty else { return }
            do throws(File.System.Write.Streaming.Error) {
                try File.System.Write.Streaming.write(chunk: bytes.span, to: context)
            } catch {
                throw .file(error)
            }
        }

        public func append(_ raster: Raster<Pixel.BGRA>) throws(Error) {
            try append(Motion.Take.Frame(raster))
        }

        @discardableResult
        public func finish() throws(Error) -> Motion.Take {
            guard open else { throw .finished }
            let tail = writer.tail()
            do throws(File.System.Write.Streaming.Error) {
                try File.System.Write.Streaming.write(chunk: tail.span, to: context)
                try File.System.Write.Streaming.commit(context)
            } catch {
                throw .file(error)
            }
            open = false
            return writer.take(reading: Motion.Take.reading(path))
        }
    }
#endif

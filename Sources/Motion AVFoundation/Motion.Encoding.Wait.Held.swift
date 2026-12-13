#if Encoding && canImport(AVFoundation)
    import AVFoundation
    import Thread
    import Motion

    extension Motion.Encoding.Wait {
        actor Held<Value> {
            let value: Value
            nonisolated let executor: Thread::Thread.Executor

            init(_ value: sending Value) {
                self.value = value
                self.executor = Thread::Thread.Executor()
            }
        }
    }

    extension Motion.Encoding.Wait.Held {
        nonisolated var unownedExecutor: UnownedSerialExecutor {
            unsafe executor.asUnownedSerialExecutor()
        }
    }

    extension Motion.Encoding.Wait.Held where Value == Motion.Encoding.Samples {
        func next(failing failure: (Swift.String) -> Motion.Encoding.Error) async throws(Motion.Encoding.Error) -> CMReadySampleBuffer<CMSampleBuffer.DynamicContent>? {
            try await Motion.Encoding.framework(failing: failure) { try await value.next() }
        }
    }

    extension Motion.Encoding.Wait.Held where Value == AVAssetWriterInput.SampleBufferReceiver {
        func append(_ sample: CMReadySampleBuffer<CMSampleBuffer.DynamicContent>) async throws(Motion.Encoding.Error) {
            try await Motion.Encoding.framework(failing: Motion.Encoding.Error.writer) { try await value.append(sample) }
        }

        func finish() {
            value.finish()
        }
    }

    extension Motion.Encoding.Wait.Held where Value == AVAssetWriterInput.PixelBufferReceiver {
        func append(_ frame: Raster<Pixel.BGRA>, at time: CMTime, attributes: CVPixelBufferCreationAttributes) async throws(Motion.Encoding.Error) {
            try await Motion.Encoding.framework(failing: Motion.Encoding.Error.writer) {
                var buffer = if let pool = value.pixelBufferPool { try pool.makeMutablePixelBuffer() } else { try CVMutablePixelBuffer(attributes) }
                Motion.Encoding.copy(frame, into: &buffer)
                try await value.append(CVReadOnlyPixelBuffer(buffer), with: time)
            }
        }

        func append(_ buffer: CVReadOnlyPixelBuffer, at time: CMTime) async throws(Motion.Encoding.Error) {
            try await Motion.Encoding.framework(failing: Motion.Encoding.Error.writer) {
                try await value.append(buffer, with: time)
            }
        }

        func finish() {
            value.finish()
        }
    }

    extension Motion.Encoding.Wait.Held where Value == AVAssetWriter {
        func finish() async -> Swift.String? {
            await withCheckedContinuation { finished in value.finishWriting { finished.resume() } }
            return value.status == .completed ? nil : value.error?.localizedDescription ?? "not completed"
        }
    }
#endif

#if Encoding && canImport(AVFoundation)
    import AVFoundation
    import Thread_Executor
    import Motion

    extension Motion.Encoding.Wait {
        /// One of AVFoundation's objects that is used a call at a time, held on a thread of its own, a
        /// `Kernel.Thread.Executor` of swift-executors: a reader's provider, a writer's receiver, a writer. Its calls
        /// run on that thread, one at a time and never concurrently, as AVFoundation asks; a call left behind past
        /// its limit keeps that thread, and the object is asked nothing more.
        actor Held<Value> {
            let value: Value
            nonisolated let executor: Kernel.Thread.Executor

            init(_ value: sending Value) {
                self.value = value
                self.executor = Kernel.Thread.Executor()
            }
        }
    }

    extension Motion.Encoding.Wait.Held {
        nonisolated var unownedExecutor: UnownedSerialExecutor {
            unsafe executor.asUnownedSerialExecutor()
        }
    }

    extension Motion.Encoding.Wait.Held where Value == Motion.Encoding.Samples {
        /// The provider's next sample, a failure of the provider's own failing with `failure`.
        func next(failing failure: (Swift.String) -> Motion.Encoding.Error) async throws(Motion.Encoding.Error) -> CMReadySampleBuffer<CMSampleBuffer.DynamicContent>? {
            try await Motion.Encoding.framework(failing: failure) { try await value.next() }
        }
    }

    extension Motion.Encoding.Wait.Held where Value == AVAssetWriterInput.SampleBufferReceiver {
        /// The sample appended to the writer's input, a failure to append failing with `.writer`.
        func append(_ sample: CMReadySampleBuffer<CMSampleBuffer.DynamicContent>) async throws(Motion.Encoding.Error) {
            try await Motion.Encoding.framework(failing: Motion.Encoding.Error.writer) { try await value.append(sample) }
        }

        /// The writer's input finished.
        func finish() {
            value.finish()
        }
    }

    extension Motion.Encoding.Wait.Held where Value == AVAssetWriterInput.PixelBufferReceiver {
        /// A frame copied into a pixel buffer, from the receiver's pool where it has one, and appended at `time`; a
        /// failure to make the buffer or to append it fails with `.writer`.
        func append(_ frame: Raster<Pixel.BGRA>, at time: CMTime, attributes: CVPixelBufferCreationAttributes) async throws(Motion.Encoding.Error) {
            try await Motion.Encoding.framework(failing: Motion.Encoding.Error.writer) {
                var buffer = if let pool = value.pixelBufferPool { try pool.makeMutablePixelBuffer() } else { try CVMutablePixelBuffer(attributes) }
                Motion.Encoding.copy(frame, into: &buffer)
                try await value.append(CVReadOnlyPixelBuffer(buffer), with: time)
            }
        }

        /// A pixel buffer that already holds a frame, appended at `time` as it is; a failure to append it fails with
        /// `.writer`.
        func append(_ buffer: CVReadOnlyPixelBuffer, at time: CMTime) async throws(Motion.Encoding.Error) {
            try await Motion.Encoding.framework(failing: Motion.Encoding.Error.writer) {
                try await value.append(buffer, with: time)
            }
        }

        /// The writer's input finished.
        func finish() {
            value.finish()
        }
    }

    extension Motion.Encoding.Wait.Held where Value == AVAssetWriter {
        /// The writer finished: nil when it completed, and otherwise why not.
        func finish() async -> Swift.String? {
            await withCheckedContinuation { finished in value.finishWriting { finished.resume() } }
            return value.status == .completed ? nil : value.error?.localizedDescription ?? "not completed"
        }
    }
#endif

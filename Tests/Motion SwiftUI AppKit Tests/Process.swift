#if Window && canImport(AppKit)
    import Foundation

    enum Fixture {
        static var products: URL? {
            var image = unsafe Dl_info()
            guard unsafe dladdr(#dsohandle, &image) != 0, let name = unsafe image.dli_fname else { return nil }
            var url = URL(fileURLWithPath: unsafe String(cString: name))
            while url.pathExtension != "xctest", url.path != "/" { url.deleteLastPathComponent() }
            return url.path == "/" ? nil : url.deletingLastPathComponent()
        }

        static var library: String? { products?.appending(path: "libClock Interposed Interposition.dylib").path }

        static func run(_ arguments: [String], inserting: Bool) async -> [String: [String]] {
            await withCheckedContinuation { ended in
                DispatchQueue.global().async { ended.resume(returning: waiting(arguments, inserting: inserting)) }
            }
        }

        static func waiting(_ arguments: [String], inserting: Bool) -> [String: [String]] {
            guard let products, let library else { return [:] }
            let process = Process()
            process.executableURL = products.appending(path: "Motion Fixture")
            process.arguments = arguments
            var environment = ProcessInfo.processInfo.environment
            environment["DYLD_INSERT_LIBRARIES"] = inserting ? library : nil
            process.environment = environment
            let pipe = Pipe()
            let complaints = Pipe()
            process.standardOutput = pipe
            process.standardError = complaints
            // swift-linter:disable:next do throws for typed catch
            // REASON: Process.run throws untyped; a fixture that cannot start prints nothing and every expectation on it fails.
            do {
                try process.run()
            } catch {
                return ["status": ["not started: \(error)"]]
            }
            let overdue = DispatchWorkItem { process.terminate() }
            DispatchQueue.global().asyncAfter(deadline: .now() + .seconds(90), execute: overdue)
            defer { overdue.cancel() }
            let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            let complaint = String(decoding: complaints.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            var lines: [String: [String]] = ["status": ["\(process.terminationReason == .exit ? "exit" : "signal") \(process.terminationStatus)"]]
            if !complaint.isEmpty { lines["stderr"] = [String(complaint.prefix(600))] }
            for line in output.split(separator: "\n") {
                let parts = line.split(separator: "=", maxSplits: 1)
                guard parts.count == 2 else { continue }
                lines[String(parts[0]), default: []].append(String(parts[1]))
            }
            return lines
        }
    }
#endif

#if Encoding && canImport(AVFoundation)
    struct Box {
        let bytes: [UInt8]

        init(_ bytes: [UInt8]) {
            self.bytes = bytes
        }

        func offset(of type: String) -> Int? {
            let tag = Array(type.utf8)
            return bytes.indices.dropLast(4).first { bytes[$0..<$0 + 4].elementsEqual(tag) }
        }

        func integer(at offset: Int, bytes count: Int) -> Int {
            bytes[offset..<offset + count].reduce(0) { $0 << 8 | Int($1) }
        }

        var colour: (codes: String, full: Bool)? {
            guard let at = offset(of: "colr"), bytes[at + 4..<at + 8].elementsEqual(Array("nclx".utf8)) else { return nil }
            let codes = "\(integer(at: at + 8, bytes: 2))-\(integer(at: at + 10, bytes: 2))-\(integer(at: at + 12, bytes: 2))"
            return (codes, bytes[at + 14] & 0x80 != 0)
        }

        func timescale(_ type: String) -> Int? { offset(of: type).map { integer(at: $0 + 16, bytes: 4) } }

        var durations: (count: Int, ticks: Int)? {
            offset(of: "stts").map { (integer(at: $0 + 12, bytes: 4), integer(at: $0 + 16, bytes: 4)) }
        }
    }
#endif

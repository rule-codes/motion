#if Picture
    import Byte

    extension `Picture Tests` {
        static var boxes: [Byte] {
            func two(_ value: Int) -> [UInt8] { [UInt8(truncatingIfNeeded: value >> 8), UInt8(truncatingIfNeeded: value)] }
            func four(_ value: Int) -> [UInt8] { two(value >> 16) + two(value) }
            func padded(_ bytes: [UInt8], to count: Int) -> [UInt8] { bytes + [UInt8](repeating: 0, count: count - bytes.count) }
            let points = [(100, 0), (600, 0), (0, 700), (-600, 0)]
            let box =
                two(1) + two(0) + two(0) + two(0) + two(0) + two(3) + two(0)
                + points.map { _ in 1 } + points.flatMap { two($0.0) } + points.flatMap { two($0.1) }
            let head = padded(four(0x0001_0000) + four(0) + four(0) + four(0x5F0F_3CF5) + two(0) + two(1000), to: 50) + two(1) + two(0)
            let hhea = padded(four(0x0001_0000) + two(800) + two(-200) + two(0) + two(700), to: 34) + two(2)
            let characters = (0..<256).map { code -> UInt8 in code == 0x20 ? 0 : 1 }
            let tables: [(tag: Swift.String, bytes: [UInt8])] = [
                ("cmap", two(0) + two(1) + two(0) + two(3) + four(12) + two(0) + two(262) + two(0) + characters),
                ("glyf", box),
                ("head", head),
                ("hhea", hhea),
                ("hmtx", two(700) + two(0) + two(700) + two(0)),
                ("loca", four(0) + four(0) + four(box.count)),
                ("maxp", four(0x0000_5000) + two(2)),
                ("name", two(0) + two(0) + two(6)),
                ("post", padded(four(0x0003_0000), to: 32)),
            ]
            var offset = 12 + 16 * tables.count
            var directory = four(0x0001_0000) + two(tables.count) + two(0) + two(0) + two(0)
            for table in tables {
                directory += Array(table.tag.utf8) + four(0) + four(offset) + four(table.bytes.count)
                offset += table.bytes.count
            }
            return (directory + tables.flatMap(\.bytes)).map { Byte(bitPattern: $0) }
        }
    }
#endif

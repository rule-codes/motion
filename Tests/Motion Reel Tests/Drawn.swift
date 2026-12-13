#if Timeline
    import Picture

    enum Drawn {
        static func rectangle(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ color: Picture.Color) -> Picture.Element {
            let corners: [Picture.Plane.Point<2>] = [.init([x, y]), .init([x + width, y]), .init([x + width, y + height]), .init([x, y + height])]
            let sides = zip(corners, corners.dropFirst() + corners.prefix(1)).map { start, end in
                Picture.Plane.Path.Segment.line(.init(start: start, end: end))
            }
            let path = Picture.Plane.Path(subpaths: [.init(start: corners[0], segments: sides, isClosed: true)])
            return .shape(Picture.Shape(path, fill: .init(.solid(color))))
        }

        static let still: Picture.Image = Picture.Image(
            [
                rectangle(0, 0, 12, 12, Picture.Color(red: 0.1, green: 0.2, blue: 0.5)),
                rectangle(3, 2, 6.5, 4.25, Picture.Color(red: 0.9, green: 0.8, blue: 0.1, alpha: 0.6)),
            ],
            in: Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 12, ury: 12),
            scale: 2
        )

        static func square(_ x: Double, _ y: Double, _ side: Double, _ paint: Picture.Paint) -> Picture.Element {
            guard case .shape(var shape) = rectangle(x, y, side, side, .black) else { return rectangle(x, y, side, side, .black) }
            shape.fill = .init(paint)
            return .shape(shape)
        }

        @Sendable static func picture(_ position: Ordinal) -> Picture {
            let step = Double(Int(bitPattern: position))
            var moved = still
            moved.placement = Matrix<3, 3, Double>(Picture.Transform(rows: [[1, 0, 30], [0, 1, 14]])).multiplied(by: moved.placement)
            return [
                square(2, 2, 12, .image(still)),
                square(30, 14, 12, .image(moved)),
                rectangle(4 + step * 2.5, 6 + step * 0.75, 9, 7, Picture.Color(red: 0.85, green: 0.35, blue: 0.2, alpha: 0.8)),
                .layer(.init([rectangle(40 - step * 3, 3, 6, 20, Picture.Color(red: 0.2, green: 0.7, blue: 0.4))], effects: [.blur(.init(deviation: 1.5))])),
            ]
        }
    }
#endif

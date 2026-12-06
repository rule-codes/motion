#if Window && Formatter && canImport(AppKit)
    import Motion
    import Motion_Preview
    import SwiftUI

    extension Motion.Preview {
        struct Strip {
            let stage: Stage
        }
    }

    extension Motion.Preview.Strip: View {
        var body: some View {
            GeometryReader { geometry in
                Canvas { context, size in
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.12)))
                    guard let film = stage.player?.film else { return }
                    for (index, cell) in film.cells(across: size.width).enumerated() {
                        let rect = CGRect(x: cell.x, y: 0, width: cell.width, height: size.height).insetBy(dx: 0.5, dy: 0)
                        context.fill(Path(rect), with: .color(Color(white: index.isMultiple(of: 2) ? 0.28 : 0.2)))
                        let name = context.resolve(Text(cell.mark.name).font(.system(size: 11)).foregroundStyle(.white))
                        if name.measure(in: CGSize(width: Double.infinity, height: size.height)).width + 8 <= cell.width {
                            context.draw(name, at: CGPoint(x: rect.minX + 4, y: rect.midY), anchor: .leading)
                        }
                    }
                    let x = film.x(of: stage.position, across: size.width)
                    context.fill(Path(CGRect(x: x - 1, y: 0, width: 2, height: size.height)), with: .color(.red))
                }
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in stage.seek(x: drag.location.x, across: geometry.size.width) })
            }
        }
    }
#endif

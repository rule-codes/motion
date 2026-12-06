#if Window && Formatter && canImport(AppKit)
    import Motion
    import Motion_Preview
    import SwiftUI

    extension Motion.Preview {
        struct Viewer {
            let stage: Stage
            @FocusState var focused: Bool
        }
    }

    extension Motion.Preview.Viewer: View {
        var body: some View {
            VStack(spacing: 0) {
                ZStack {
                    Color.black
                    if let image = stage.image {
                        Image(decorative: image, scale: 1).interpolation(.none).resizable().aspectRatio(contentMode: .fit)
                    }
                }
                .frame(minWidth: 320, minHeight: 180)
                Motion.Preview.Strip(stage: stage).frame(height: Motion.Preview.Stage.strip)
                Text(stage.readout)
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, minHeight: Motion.Preview.Stage.line, maxHeight: Motion.Preview.Stage.line, alignment: .leading)
            }
            .background(.black)
            .focusable()
            .focusEffectDisabled()
            .focused($focused)
            .onKeyPress(keys: [.space, .leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
                stage.press(press.key)
                return .handled
            }
            .onAppear {
                focused = true
                if let film = stage.player?.film { stage.fit(film) }
            }
            .task { await stage.play() }
        }
    }
#endif

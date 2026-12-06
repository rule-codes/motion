#if Window && Formatter && canImport(AppKit)
    import AppKit
    import Motion
    import Motion_Preview
    import Raster_CoreGraphics
    import Observation
    import SwiftUI

    extension Motion.Preview {
        @MainActor @Observable final class Stage {
            var player: Player?
            var position: Ordinal = .zero
            var image: CGImage?
            @ObservationIgnored var generation = 0
            @ObservationIgnored var asking = false
            @ObservationIgnored var held: (position: Ordinal, generation: Int)?
            /// The films followed, and the image asked for.
            @ObservationIgnored var following: Task<Void, Never>?
            @ObservationIgnored var drawing: Task<Void, Never>?
            @ObservationIgnored let clock = ContinuousClock()
            @ObservationIgnored let start: ContinuousClock.Instant

            init() {
                start = clock.now
            }

            isolated deinit {
                following?.cancel()
                drawing?.cancel()
            }
        }
    }

    extension Motion.Preview.Stage {
        static var strip: Double { 26 }

        static var line: Double { 22 }

        static var identifier: String { "motion.preview" }

        var now: Duration { start.duration(to: clock.now) }

        var readout: String {
            guard let player else { return "waiting for a film" }
            return player.film.readout(at: position) + (player.playing ? "" : " · paused")
        }

        /// Shows each film as it comes, until the stage is let go.
        func follow(_ films: some AsyncSequence<Motion.Preview.Film, Never> & Sendable) {
            following = Task { [weak self] in
                for await film in films { self?.show(film) }
            }
        }

        func show(_ film: Motion.Preview.Film) {
            if var player {
                player.replace(with: film, at: now)
                self.player = player
            } else {
                player = Motion.Preview.Player(film: film, at: now)
            }
            generation += 1
            fit(film)
            tick()
        }

        func fit(_ film: Motion.Preview.Film) {
            guard let window = NSApplication.shared.windows.first(where: { $0.identifier == NSUserInterfaceItemIdentifier(Self.identifier) }), film.width != .zero else { return }
            let width = window.contentLayoutRect.width
            let covered = (window.contentView?.frame.height ?? window.contentLayoutRect.height) - window.contentLayoutRect.height
            let height = width * Double(Int(bitPattern: film.height)) / Double(Int(bitPattern: film.width)) + Self.strip + Self.line + covered
            window.contentAspectRatio = CGSize(width: width, height: height)
            window.setContentSize(CGSize(width: width, height: height.rounded()))
        }

        func play() async {
            while !Task.isCancelled {
                tick()
                do {
                    try await clock.sleep(for: .milliseconds(4))
                } catch {
                    return
                }
            }
        }

        func tick() {
            guard let player else { return }
            let wanted = player.position(at: now)
            if wanted != position { position = wanted }
            guard !asking else { return }
            if let held, held.position == wanted, held.generation == generation { return }
            asking = true
            let film = player.film
            let generation = generation
            drawing = Task {
                let image = await Self.image(of: film, at: wanted)
                self.arrive(image, at: wanted, generation: generation)
            }
        }

        func arrive(_ image: CGImage?, at position: Ordinal, generation: Int) {
            asking = false
            guard generation == self.generation else { return tick() }
            if let image { self.image = image }
            held = (position, generation)
            tick()
        }

        @concurrent nonisolated static func image(of film: Motion.Preview.Film, at position: Ordinal) async -> CGImage? {
            await film.frame(position)?.image
        }

        func press(_ key: KeyEquivalent) {
            let now = now
            switch key {
            case .leftArrow:
                player?.back(at: now)

            case .rightArrow:
                player?.forward(at: now)

            case .upArrow:
                player?.previous(at: now)

            case .downArrow:
                player?.next(at: now)

            default:
                player?.toggle(at: now)
            }
            tick()
        }

        func seek(x: Double, across width: Double) {
            guard let film = player?.film else { return }
            player?.seek(to: film.position(at: x, across: width), at: now)
            tick()
        }
    }
#endif

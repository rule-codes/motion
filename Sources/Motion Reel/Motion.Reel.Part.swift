#if Timeline
    public import Motion
    public import Picture

    extension Motion.Reel {
        public struct Part: Sendable {
            public let key: Key
            public let frames: Cardinal
            let drawing: Motion.Reel<Key>.Drawing

            public init(
                keeping key: Key,
                frames: Cardinal,
                building: @escaping @Sendable () throws(Typesetting.Error) -> @Sendable (Frame, Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture
            ) {
                self.key = key
                self.frames = frames
                self.drawing = Drawing(building)
            }

            public init(
                _ key: Key,
                frames: Cardinal,
                building: @escaping @Sendable () throws(Typesetting.Error) -> @Sendable (Frame) -> Picture::Picture
            ) {
                self.init(keeping: key, frames: frames) { () throws(Typesetting.Error) in
                    let picture = try building()
                    return { frame, _ in picture(frame) }
                }
            }

            public init(_ key: Key, frames: Cardinal, picture: @escaping @Sendable (Frame) -> Picture::Picture) {
                self.init(key, frames: frames, building: { picture })
            }
        }
    }

    extension Motion.Reel.Part {
        public func picture(_ frame: Motion.Reel<Key>.Frame, keeping kept: Picture::Picture.Kept = Picture::Picture.Kept()) throws(Motion.Reel<Key>.Error) -> Picture::Picture {
            do throws(Typesetting.Error) {
                return try drawing.picture(frame, keeping: kept)
            } catch {
                throw .building(key, error)
            }
        }

        public init<State>(
            _ key: Key,
            scene: Motion.Scene<State>,
            building: @escaping @Sendable () throws(Typesetting.Error) -> @Sendable (State) -> Picture::Picture
        ) {
            self.init(key, frames: scene.frames) { () throws(Typesetting.Error) in
                let picture = try building()
                return { frame in picture(scene.state(scene.rate.centre(of: Integer(Int(bitPattern: frame.position))))) }
            }
        }

        public init<State>(
            _ key: Key,
            scene: Motion.Scene<State>,
            picture: @escaping @Sendable (State) -> Picture::Picture
        ) {
            self.init(key, scene: scene, building: { picture })
        }
    }
#endif

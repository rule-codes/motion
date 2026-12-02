#if Timeline
    public import Motion
    public import Picture

    extension Motion.Reel {
        /// A part of a reel: its key, how many frames it lasts, and the picture of each of its own frames.
        ///
        /// What draws the pictures may be built only when it is first needed: a part made with a function that
        /// builds its drawing has it called by the first frame of the part that is drawn, once for whoever draws,
        /// and never before, so a reel of costly scenes builds only the scenes of the frames it draws. The building may fail
        /// as `Typesetting.Text` does, when words do not set; it is not called again there, and every frame of the part
        /// then fails with `Motion.Reel.Error.building` of the part's key and that failure. The count of frames is
        /// given beforehand, so a reel's length, its places and its positions build nothing.
        public struct Part: Sendable {
            public let key: Key
            public let frames: Cardinal
            let drawing: Motion.Reel<Key>.Drawing

            /// A part whose drawing is built the first time one of its frames is drawn, and is lent what is kept from
            /// one frame to the next.
            public init(
                keeping key: Key,
                frames: Cardinal,
                building: @escaping @Sendable () throws(Typesetting.Error) -> @Sendable (Frame, Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture
            ) {
                self.key = key
                self.frames = frames
                self.drawing = Drawing(building)
            }

            /// A part whose drawing is built the first time one of its frames is drawn, and keeps nothing from one
            /// frame to the next.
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

            /// A part whose drawing is there already.
            public init(_ key: Key, frames: Cardinal, picture: @escaping @Sendable (Frame) -> Picture::Picture) {
                self.init(key, frames: frames, building: { picture })
            }
        }
    }

    extension Motion.Reel.Part {
        /// The picture of a frame of the part, counted from zero at its start, building the part's drawing first
        /// where it is not kept. It fails with `.building` of the part's key when the drawing
        /// could not be built.
        public func picture(_ frame: Motion.Reel<Key>.Frame, keeping kept: Picture::Picture.Kept = Picture::Picture.Kept()) throws(Motion.Reel<Key>.Error) -> Picture::Picture {
            do throws(Typesetting.Error) {
                return try drawing.picture(frame, keeping: kept)
            } catch {
                throw .building(key, error)
            }
        }

        /// A scene as a part whose drawing is built the first time one of its frames is drawn: its frames, each
        /// drawn from the state the scene has at the frame's center at the scene's own rate, which is the reel's
        /// when the scene is to play at its own speed.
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

        /// A scene as a part, drawn by a drawing that is there already.
        public init<State>(
            _ key: Key,
            scene: Motion.Scene<State>,
            picture: @escaping @Sendable (State) -> Picture::Picture
        ) {
            self.init(key, scene: scene, building: { picture })
        }
    }
#endif

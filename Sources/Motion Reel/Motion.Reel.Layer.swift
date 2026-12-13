#if Timeline
    public import Motion
    public import Picture
    public import Timeline

    extension Motion.Reel {
        public struct Layer: Sendable {
            public let key: Key
            public let lifetime: Range<Rational>
            let drawing: Motion.Reel<Key>.Drawing

            public init(
                keeping key: Key,
                over lifetime: Range<Rational>,
                building: @escaping @Sendable () throws(Typesetting.Error) -> @Sendable (Motion.Reel<Key>.Frame, Picture::Picture.Kept) throws(Typesetting.Error) -> Picture::Picture
            ) {
                self.key = key
                self.lifetime = lifetime
                self.drawing = Drawing(building)
            }

            public init(
                _ key: Key,
                over lifetime: Range<Rational>,
                building: @escaping @Sendable () throws(Typesetting.Error) -> @Sendable (Motion.Reel<Key>.Frame) -> Picture::Picture
            ) {
                self.init(
                    keeping: key,
                    over: lifetime,
                    building: { () throws(Typesetting.Error) in
                        let picture = try building()
                        return { frame, _ in picture(frame) }
                    }
                )
            }

            public init(
                _ key: Key,
                over lifetime: Range<Rational>,
                content: @escaping @Sendable (Motion.Reel<Key>.Frame) -> Picture::Picture
            ) {
                self.init(key, over: lifetime, building: { content })
            }

            public init(_ key: Key, _ timeline: Timeline.Layer<@Sendable (Motion.Reel<Key>.Frame) -> Picture::Picture>) {
                self.init(key, over: timeline.lifetime, content: timeline.content)
            }
        }
    }

    extension Motion.Reel.Layer {
        public func alive(at time: Rational) -> Bool {
            lifetime.contains(time)
        }

        public func picture(_ frame: Motion.Reel<Key>.Frame, keeping kept: Picture::Picture.Kept = Picture::Picture.Kept()) throws(Motion.Reel<Key>.Error) -> Picture::Picture {
            do throws(Typesetting.Error) {
                return try drawing.picture(frame, keeping: kept)
            } catch {
                throw .building(key, error)
            }
        }
    }
#endif

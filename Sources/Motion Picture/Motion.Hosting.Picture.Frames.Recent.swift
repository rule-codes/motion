#if Picture
    import Hash_Table_Primitive
    import Motion
    import Picture
    import Picture_Drawing

    extension Motion.Hosting.Picture.Frames {
        /// The pictures drawn last and their rasters, so that a frame whose picture equals one drawn or being drawn
        /// is not drawn again: a still held over many frames is drawn once.
        ///
        /// A picture is first claimed by the frame that draws it. A frame of the same run that asks while it is
        /// being drawn is left with it, and the frame that draws it makes that one too once its raster is there, so
        /// none waits for another. A frame of another run, as a feed's next stretch is, draws the picture itself,
        /// since the frame drawing it hands what it makes to its own run only. The rasters of the last `keeping`
        /// pictures drawn are kept, for frames that ask later. A key is hashed before it asks, so a turn here only
        /// looks it up.
        actor Recent {
            let keeping: Int
            var entries: [Hash.Once<Picture::Picture>: Entry] = [:]
            var order: [Hash.Once<Picture::Picture>] = []
            var runs = 0

            init(keeping: Int = 4) {
                self.keeping = Swift.max(keeping, 1)
            }
        }
    }

    extension Motion.Hosting.Picture.Frames.Recent {
        /// A run of frames of its own, whose frames are left only with a frame of the same run.
        func run() -> Int {
            runs += 1
            return runs
        }

        /// The raster of a picture drawn, or this frame left with the one of its run drawing it, or the picture made
        /// this frame's to draw: when no frame draws it, or one of another run does.
        func claim(_ picture: Hash.Once<Picture::Picture>, _ waiting: Waiting) -> Claim {
            switch entries[picture] {
            case .drawn(let raster):
                return .drawn(raster)

            case .drawing(let run, var left) where run == waiting.run:
                left.append(waiting)
                entries[picture] = .drawing(run: run, left)
                return .left

            case .drawing:
                return .owner

            case nil:
                entries[picture] = .drawing(run: waiting.run, [])
                return .owner
            }
        }

        /// Keeps a picture's raster, lets go of the oldest beyond `keeping`, and gives the frames of the run left
        /// with it; none to a frame that drew it beside the run that claimed it.
        func drawn(_ picture: Hash.Once<Picture::Picture>, _ raster: Picture::Picture.Drawing.Pixels, run: Int) -> [Waiting] {
            guard case .drawing(let owner, let left) = entries[picture], owner == run else { return [] }
            entries[picture] = .drawn(raster)
            order.append(picture)
            while order.count > keeping {
                entries[order.removeFirst()] = nil
            }
            return left
        }

        /// Lets go of a picture whose drawing failed; the frames left with it are never made, and the failure is
        /// thrown instead.
        func failed(_ picture: Hash.Once<Picture::Picture>, run: Int) {
            if case .drawing(let owner, _) = entries[picture], owner == run { entries[picture] = nil }
        }
    }
#endif

#if Picture
    import Hash
    import Motion
    import Picture
    import Picture_Drawing

    extension Motion.Hosting.Picture.Frames {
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
        func run() -> Int {
            runs &+= 1
            return runs
        }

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

        func drawn(_ picture: Hash.Once<Picture::Picture>, _ raster: Picture::Picture.Drawing.Pixels, run: Int) -> [Waiting] {
            guard case .drawing(let owner, let left) = entries[picture], owner == run else { return [] }
            entries[picture] = .drawn(raster)
            order.append(picture)
            while order.count > keeping {
                entries[order.removeFirst()] = nil
            }
            return left
        }

        func failed(_ picture: Hash.Once<Picture::Picture>, run: Int) {
            if case .drawing(let owner, _) = entries[picture], owner == run { entries[picture] = nil }
        }
    }
#endif

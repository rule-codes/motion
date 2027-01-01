#if Window && canImport(AppKit)
    import Test_Apple
    import Standard_Library_Extensions_Test_Support
    import Testing

    @Suite(.hang, .deadline(.seconds(120))) struct `Clock Tests` {
        @Test func `a frame starts at its exact time cut to whole nanoseconds, so 30000 frames at 29.97 end at 1001 seconds`() async {
            let found = await Fixture.run(["frames"], inserting: true)
            #expect(found["status"] == ["exit 0"] && found["stderr"] == nil, "\(found["status"] ?? []) \(found["stderr"] ?? [])")
            #expect(found["frames"] == ["true"])
            #expect(found["starts"] == ["beyond"])
            #expect(found["frame"] == ["done"])
            #expect(found["exact"] == ["true"])
        }

        @Test func `frames are counted from the origin given, and the clock still never runs backwards`() async {
            let found = await Fixture.run(["frames"], inserting: true)
            #expect(found["later"] == ["done"])
            #expect(found["from"] == ["true"])
            #expect(found["earlier"] == ["backwards"])
        }
    }
#endif

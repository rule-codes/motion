# motion

Use this package when you render a video frame by frame from SwiftUI views on macOS and need exact timing and a correctly tagged MP4.

Class: composition.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/motion", branch: "main")`
- `.product(name: "Motion", package: "motion")`
- `.product(name: "Motion AVFoundation", package: "motion")`
- `.product(name: "Motion SwiftUI AppKit", package: "motion")`
- `.product(name: "Motion Preview", package: "motion")`, which needs `traits: ["Preview"]` on the `.package` line
- `.product(name: "Motion Take File", package: "motion")`, which needs `traits: ["File"]` on the `.package` line
- `.product(name: "Motion Picture", package: "motion")`, which needs `traits: ["Picture"]` on the `.package` line
- `.product(name: "Motion Reel", package: "motion")`
- `.product(name: "Motion Reel Metal", package: "motion")`, which needs `traits: ["Metal"]` on the `.package` line

## Products

- `Motion` (library)
- `Motion AVFoundation` (library)
- `Motion SwiftUI AppKit` (library)
- `Motion Preview` (library)
- `Motion Take File` (library)
- `Motion Picture` (library)
- `Motion Reel` (library)
- `Motion Reel Metal` (library)

## Traits

- `Timeline`
- `Picture`
- `FileSystem`
- `Encoding`
- `Window`
- `Formatter`
- `File`
- `Preview`
- `Metal`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Motion

- `Motion` (enum)
- `Motion.Format` (struct)
- `Motion.Hosting` (enum)
- `Motion.Render` (enum)
- `Motion.Render.Comparison` (struct)
- `Motion.Render.Comparison.Lowest` (struct)
- `Motion.Render.Verdict` (enum)
- `Motion.Review` (enum)
- `Motion.Review.Change` (struct)
- `Motion.Scene` (struct)
- `Motion.Scene.Plan` (struct)
- `Motion.Take` (struct)
- `Motion.Take.Edge` (enum)
- `Motion.Take.Error` (enum)
- `Motion.Take.Frame` (struct)
- `Motion.Take.Writer` (struct)
- `Motion.Take.Written` (enum)

### Motion_Picture

- `Motion.Hosting.Picture` (enum)
- `Motion.Hosting.Picture.Frames` (struct)
- `Motion.Hosting.Picture.Frames.Error` (enum)
- `Motion.Hosting.Picture.Frames.Feed` (class)
- `Motion.Hosting.Picture.Frames.Form` (struct)
- `Motion.Pairs` (struct)
- `Motion.Pairs.Error` (enum)
- `Motion.Pairs.Label` (struct)
- `Motion.Pairs.Pair` (struct)

### Motion_Preview

- `Motion.Preview` (enum)
- `Motion.Preview.Film` (struct)
- `Motion.Preview.Film.Cell` (struct)
- `Motion.Preview.Film.Mark` (struct)
- `Motion.Preview.Placement` (enum)
- `Motion.Preview.Player` (struct)

### Motion_Reel

- `Motion.Reel` (struct)
- `Motion.Reel.Error` (enum)
- `Motion.Reel.Frame` (struct)
- `Motion.Reel.Layer` (struct)
- `Motion.Reel.Part` (struct)
- `Motion.Reel.Place` (struct)
- `Motion.Reel.Prints` (struct)
- `Motion.Reel.Proof` (struct)
- `Motion.Reel.Sheet` (struct)

### Motion_Take_File

- `Motion.Take.Recorder` (class)
- `Motion.Take.Recorder.Error` (enum)

// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "motion",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Motion", targets: ["Motion"]),
        .library(name: "Motion AVFoundation", targets: ["Motion AVFoundation"]),
        .library(name: "Motion SwiftUI AppKit", targets: ["Motion SwiftUI AppKit"]),
        .library(name: "Motion Preview", targets: ["Motion Preview"]),
        .library(name: "Motion Take File", targets: ["Motion Take File"]),
        .library(name: "Motion Picture", targets: ["Motion Picture"]),
        .library(name: "Motion Reel", targets: ["Motion Reel"]),
        .library(name: "Motion Reel Metal", targets: ["Motion Reel Metal"]),
    ],
    traits: [
        .trait(name: "Timeline", description: "Motion Reel: a take cut on a timeline into frames, over Timeline"),
        .trait(name: "Picture", description: "Motion Picture: a take and its frames drawn as pictures of swift-picture"),
        .trait(name: "FileSystem", description: "Motion Take File: takes kept in files through swift-file-system"),
        .trait(name: "Encoding", description: "Motion AVFoundation: movies written and read through AVFoundation, with their ITU-T H 273 colour signal"),
        .trait(name: "Window", description: "Motion SwiftUI AppKit: views drawn off screen or through the window server, a live view stepped frame by frame, and with Formatter a preview's window"),
        .trait(name: "Formatter", description: "Motion Preview: films played in a window while they are made"),
        .trait(name: "File", description: "Deprecated: renamed FileSystem", enabledTraits: ["FileSystem"]),
        .trait(name: "Preview", description: "Deprecated: renamed Formatter", enabledTraits: ["Formatter"]),
        .trait(
            name: "Metal",
            description: "Motion Reel Metal: a reel's frames drawn on the GPU straight into the encoder's buffers",
            enabledTraits: ["Timeline", "Encoding"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/rate", branch: "main"),
        .package(url: "https://github.com/rule-codes/rational", branch: "main"),
        .package(url: "https://github.com/rule-codes/numeric", branch: "main"),
        .package(url: "https://github.com/rule-codes/itu-t-h-273", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/ordinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/pixel", branch: "main"),
        .package(url: "https://github.com/rule-codes/raster", branch: "main", traits: ["CoreGraphics", "Pixel"]),
        .package(url: "https://github.com/rule-codes/iec-61966", branch: "main"),
        .package(url: "https://github.com/rule-codes/picture", branch: "main", traits: ["CPU", "Coder", "Drawing", "Metal", "FileCache", "PNG"]),
        .package(url: "https://github.com/rule-codes/test", branch: "main", traits: ["Text"]),
        .package(url: "https://github.com/rule-codes/clock", branch: "main", traits: ["Interposed"]),
        .package(url: "https://github.com/rule-codes/path", branch: "main"),
        .package(url: "https://github.com/rule-codes/formatter", branch: "main", traits: ["Number"]),
        .package(url: "https://github.com/rule-codes/file-system", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-1951", branch: "main"),
        .package(url: "https://github.com/rule-codes/nist-fips-180-4", branch: "main"),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/matrix", branch: "main"),
        .package(url: "https://github.com/rule-codes/vector", branch: "main"),
        .package(url: "https://github.com/rule-codes/binary", branch: "main"),
        .package(url: "https://github.com/rule-codes/integer", branch: "main"),
        .package(url: "https://github.com/rule-codes/sample", branch: "main"),
        .package(url: "https://github.com/rule-codes/level", branch: "main"),
        .package(url: "https://github.com/rule-codes/file-cache", branch: "main"),
        .package(url: "https://github.com/rule-codes/thread", branch: "main"),
        .package(url: "https://github.com/rule-codes/hash", branch: "main"),
        .package(url: "https://github.com/rule-codes/dependency", branch: "main"),
        .package(url: "https://github.com/rule-codes/signal", branch: "main"),
        .package(url: "https://github.com/rule-codes/timeline", branch: "main"),
    ],
    targets: [
        .target(
            name: "Motion",
            dependencies: [
                .product(name: "Rate", package: "rate"),
                .product(name: "Rational", package: "rational"),
                .product(name: "Numeric", package: "numeric"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Ordinal", package: "ordinal"),
                .product(name: "Pixel", package: "pixel"),
                .product(name: "Raster", package: "raster"),
                .product(name: "Raster Pixel", package: "raster"),
                .product(name: "IEC 61966", package: "iec-61966"),
                .product(name: "NIST FIPS 180-4", package: "nist-fips-180-4"),
                .product(name: "IETF RFC 1951", package: "ietf-rfc-1951"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Binary", package: "binary"),
                .product(name: "Integer", package: "integer"),
                .product(name: "Sample", package: "sample"),
                .product(name: "Level", package: "level"),
            ]
        ),
        .target(
            name: "Motion Picture",
            dependencies: [
                .target(name: "Motion"),
                .product(name: "Picture", package: "picture", condition: .when(traits: ["Picture"])),
                .product(name: "Picture Coder", package: "picture", condition: .when(traits: ["Picture"])),
                .product(name: "Pixel", package: "pixel", condition: .when(traits: ["Picture"])),
                .product(name: "Picture CPU", package: "picture", condition: .when(traits: ["Picture"])),
                .product(name: "Picture Drawing", package: "picture", condition: .when(traits: ["Picture"])),
                .product(name: "Picture PNG", package: "picture", condition: .when(traits: ["Picture"])),
                .product(name: "Picture Store", package: "picture", condition: .when(traits: ["Picture"])),
                .product(name: "Formatter", package: "formatter", condition: .when(traits: ["Picture"])),
                .product(name: "Matrix", package: "matrix", condition: .when(traits: ["Picture"])),
                .product(name: "Vector", package: "vector", condition: .when(traits: ["Picture"])),
                .product(name: "File Cache", package: "file-cache", condition: .when(traits: ["Picture"])),
                .product(name: "Thread", package: "thread", condition: .when(traits: ["Picture"])),
                .product(name: "Hash", package: "hash", condition: .when(traits: ["Picture"])),
                .product(name: "Dependency", package: "dependency", condition: .when(traits: ["Picture"])),
                .product(name: "IETF RFC 1951", package: "ietf-rfc-1951", condition: .when(traits: ["Picture"])),
                .product(name: "NIST FIPS 180-4", package: "nist-fips-180-4", condition: .when(traits: ["Picture"])),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["Picture"])),
                .product(name: "Binary", package: "binary", condition: .when(traits: ["Picture"])),
            ]
        ),
        .target(
            name: "Motion Take File",
            dependencies: [
                .target(name: "Motion"),
                .product(name: "Pixel", package: "pixel"),
                .product(name: "Raster Pixel", package: "raster"),
                .product(name: "File System", package: "file-system"),
            ]
        ),
        .target(
            name: "Motion AVFoundation",
            dependencies: [
                .target(name: "Motion"),
                .product(name: "Pixel", package: "pixel"),
                .product(name: "Raster Pixel", package: "raster"),
                .product(name: "ITU T H 273", package: "itu-t-h-273"),
                .product(name: "Thread", package: "thread"),
                .product(name: "Clock Concurrency", package: "clock"),
                .product(name: "Path", package: "path"),
                .product(name: "Path Foundation Integration", package: "path"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Signal", package: "signal"),
            ]
        ),
        .target(
            name: "Motion Screen Capture",
            dependencies: [.target(name: "Motion")]
        ),
        .target(
            name: "Motion SwiftUI AppKit",
            dependencies: [
                .target(name: "Motion"),
                .target(name: "Motion Preview"),
                .target(name: "Motion Screen Capture"),
                .product(name: "Raster CoreGraphics", package: "raster", condition: .when(traits: ["Window"])),
                .product(name: "Clock Interposed", package: "clock", condition: .when(traits: ["Window"])),
                .product(name: "Thread", package: "thread", condition: .when(traits: ["Window"])),
            ]
        ),
        .target(
            name: "Motion Preview",
            dependencies: [
                .target(name: "Motion"),
                .product(name: "Formatter", package: "formatter"),
            ]
        ),
        .executableTarget(
            name: "Motion Fixture",
            dependencies: [
                .target(name: "Motion"),
                .target(name: "Motion SwiftUI AppKit"),
                .product(name: "Clock Interposed", package: "clock"),
            ],
            path: "Tests/Motion Fixture"
        ),
        .testTarget(
            name: "Motion Tests",
            dependencies: [
                .target(name: "Motion"),
                .product(name: "Byte", package: "byte"),
                .product(name: "NIST FIPS 180-4", package: "nist-fips-180-4"),
                .product(name: "Rational", package: "rational"),
                .product(name: "Raster", package: "raster"),
                .product(name: "Level", package: "level"),
            ]
        ),
        .testTarget(
            name: "Motion Picture Tests",
            dependencies: [
                .product(name: "Test Apple", package: "test"),
                .product(name: "Path", package: "path"),
                .product(name: "Path Foundation Integration", package: "path"),
                .target(name: "Motion"),
                .target(name: "Motion Picture"),
                .target(name: "Motion AVFoundation"),
                .product(name: "Picture", package: "picture"),
                .product(name: "Picture CPU", package: "picture"),
                .product(name: "Picture Drawing", package: "picture"),
                .product(name: "Picture Store", package: "picture"),
                .product(name: "File Cache", package: "file-cache"),
                .product(name: "File System", package: "file-system"),
                .product(name: "IETF RFC 1951", package: "ietf-rfc-1951"),
                .product(name: "Dependency", package: "dependency"),
                .product(name: "Byte", package: "byte"),
            ]
        ),
        .testTarget(
            name: "Motion Take File Tests",
            dependencies: [
                .target(name: "Motion"),
                .target(name: "Motion Take File"),
                .product(name: "File System", package: "file-system"),
            ]
        ),
        .testTarget(
            name: "Motion AVFoundation Tests",
            dependencies: [
                .product(name: "Test Apple", package: "test"),
                .product(name: "Thread", package: "thread"),
                .product(name: "Clock Concurrency", package: "clock"),
                .product(name: "Path", package: "path"),
                .product(name: "Path Foundation Integration", package: "path"),
                .target(name: "Motion"),
                .target(name: "Motion AVFoundation"),
                .product(name: "Raster CoreGraphics", package: "raster"),
                .product(name: "Signal", package: "signal"),
                .product(name: "ITU T H 273", package: "itu-t-h-273"),
            ]
        ),
        .testTarget(
            name: "Motion Preview Tests",
            dependencies: [
                .target(name: "Motion"),
                .target(name: "Motion Preview"),
            ]
        ),
        .testTarget(
            name: "Motion SwiftUI AppKit Tests",
            dependencies: [
                .product(name: "Test Apple", package: "test"),
                .product(name: "Clock Interposed Interposition", package: "clock"),
                .product(name: "Clock Interposed", package: "clock"),
                .target(name: "Motion"),
                .target(name: "Motion SwiftUI AppKit"),
                .target(name: "Motion Fixture"),
                .product(name: "Raster CoreGraphics", package: "raster"),
            ]
        ),
        .target(
            name: "Motion Reel",
            dependencies: [
                .target(name: "Motion"),
                .target(name: "Motion Picture"),
                .product(name: "Picture", package: "picture"),
                .product(name: "Picture CPU", package: "picture"),
                .product(name: "Picture Drawing", package: "picture"),
                .product(name: "Picture PNG", package: "picture"),
                .product(name: "Picture Store", package: "picture"),
                .product(name: "Picture Coder", package: "picture"),
                .product(name: "File Cache", package: "file-cache"),
                .product(name: "Dependency", package: "dependency"),
                .product(name: "Timeline", package: "timeline"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Binary", package: "binary"),
            ],
            path: "Sources/Motion Reel"
        ),
        .target(
            name: "Motion Reel Metal",
            dependencies: [
                .target(name: "Motion Reel"),
                .target(name: "Motion"),
                .target(name: "Motion Picture"),
                .target(name: "Motion AVFoundation", condition: .when(platforms: [.macOS, .iOS, .tvOS, .visionOS])),
                .product(name: "Picture Metal", package: "picture", condition: .when(platforms: [.macOS, .iOS, .tvOS, .visionOS], traits: ["Metal"])),
                .product(name: "Picture", package: "picture", condition: .when(traits: ["Metal"])),
                .product(name: "Picture Store", package: "picture", condition: .when(traits: ["Metal"])),
                .product(name: "File Cache", package: "file-cache", condition: .when(traits: ["Metal"])),
                .product(name: "Thread", package: "thread", condition: .when(traits: ["Metal"])),
                .product(name: "Hash", package: "hash", condition: .when(traits: ["Metal"])),
            ],
            path: "Sources/Motion Reel Metal"
        ),
        .testTarget(
            name: "Motion Reel Tests",
            dependencies: [
                .product(name: "Picture Drawing", package: "picture"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Path", package: "path"),
                .product(name: "Path Foundation Integration", package: "path"),
                .target(name: "Motion"),
                .target(name: "Motion Reel"),
                .target(name: "Motion Picture"),
                .target(name: "Motion Take File"),
                .target(name: "Motion AVFoundation"),
                .target(name: "Motion Reel Metal", condition: .when(platforms: [.macOS, .iOS, .tvOS, .visionOS])),
                .product(name: "Picture", package: "picture"),
                .product(name: "Picture Coder", package: "picture"),
                .product(name: "Picture CPU", package: "picture"),
                .product(name: "Picture Metal", package: "picture", condition: .when(platforms: [.macOS, .iOS, .tvOS, .visionOS])),
                .product(name: "Picture PNG", package: "picture"),
                .product(name: "Timeline", package: "timeline"),
                .product(name: "Picture Store", package: "picture"),
                .product(name: "File Cache", package: "file-cache"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Thread", package: "thread"),
                .product(name: "Test Apple", package: "test"),
                .product(name: "IETF RFC 1951", package: "ietf-rfc-1951"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}

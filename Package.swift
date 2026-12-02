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
        .library(name: "Motion Encoding", targets: ["Motion Encoding"]),
        .library(name: "Motion Cache", targets: ["Motion Cache"]),
        .library(name: "Motion Window", targets: ["Motion Window"]),
        .library(name: "Motion Preview", targets: ["Motion Preview"]),
        .library(name: "Motion Take File", targets: ["Motion Take File"]),
        .library(name: "Motion Picture", targets: ["Motion Picture"]),
        .library(name: "Motion Reel", targets: ["Motion Reel"]),
        .library(name: "Motion Reel Metal", targets: ["Motion Reel Metal"]),
    ],
    traits: [
        .trait(name: "Timeline", description: "Motion Reel: a take cut on a timeline into frames, over Timeline"),
        .trait(name: "Picture", description: "Motion Picture: a take and its frames drawn as pictures of swift-picture"),
        .trait(name: "File", description: "Motion Take File: takes kept in files through swift-file-system"),
        .trait(name: "Encoding", description: "Motion Encoding: movies written and read through AVFoundation, with their ITU-T H 273 colour signal"),
        .trait(name: "Window", description: "Motion Window: views drawn through the window server, and a live view stepped frame by frame"),
        .trait(name: "Preview", description: "Motion Preview: films played in a window while they are made"),
        .trait(name: "Metal", description: "Motion Reel Metal: a reel's frames drawn on the GPU straight into the encoder's buffers"),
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
        .package(url: "https://github.com/rule-codes/picture", branch: "main", traits: ["CPU", "Coder", "Drawing", "Metal", "PNG", "Store"]),
        .package(url: "https://github.com/rule-codes/test-apple", branch: "main"),
        .package(url: "https://github.com/rule-codes/lock", branch: "main"),
        .package(url: "https://github.com/rule-codes/clock-interposed", branch: "main"),
        .package(url: "https://github.com/rule-codes/executors", branch: "main"),
        .package(url: "https://github.com/rule-codes/clock", branch: "main"),
        .package(url: "https://github.com/rule-codes/path", branch: "main"),
        .package(url: "https://github.com/rule-codes/formatter", branch: "main", traits: ["Number"]),
        .package(url: "https://github.com/rule-codes/file-system", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-1951", branch: "main"),
        .package(url: "https://github.com/rule-codes/fips-180-4", branch: "main"),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/matrix", branch: "main"),
        .package(url: "https://github.com/rule-codes/vector", branch: "main"),
        .package(url: "https://github.com/rule-codes/binary", branch: "main"),
        .package(url: "https://github.com/rule-codes/integer", branch: "main"),
        .package(url: "https://github.com/rule-codes/sample", branch: "main"),
        .package(url: "https://github.com/rule-codes/level", branch: "main"),
        .package(url: "https://github.com/rule-codes/file-cache", branch: "main"),
        .package(url: "https://github.com/rule-codes/thread", branch: "main"),
        .package(url: "https://github.com/rule-codes/hash-table", branch: "main"),
        .package(url: "https://github.com/rule-codes/witnesses", branch: "main"),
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
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .product(name: "RFC 1951", package: "ietf-rfc-1951"),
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
                .product(name: "Picture", package: "picture"),
                .product(name: "Picture Coder", package: "picture"),
                .product(name: "Pixel", package: "pixel"),
                .product(name: "Picture CPU", package: "picture"),
                .product(name: "Picture Drawing", package: "picture"),
                .product(name: "Picture PNG", package: "picture"),
                .product(name: "Picture Store", package: "picture"),
                .product(name: "Formatter", package: "formatter"),
                .product(name: "Matrix", package: "matrix"),
                .product(name: "Vector", package: "vector"),
                .product(name: "File Cache", package: "file-cache"),
                .product(name: "Thread Pool", package: "thread"),
                .product(name: "Hash Table Primitive", package: "hash-table"),
                .product(name: "Witnesses", package: "witnesses"),
                .product(name: "RFC 1951", package: "ietf-rfc-1951"),
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Binary", package: "binary"),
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
            name: "Motion Encoding",
            dependencies: [
                .target(name: "Motion"),
                .product(name: "Pixel", package: "pixel"),
                .product(name: "Raster Pixel", package: "raster"),
                .product(name: "ITU-T H 273", package: "itu-t-h-273"),
                .product(name: "Executors", package: "executors"),
                .product(name: "Clock Concurrency", package: "clock"),
                .product(name: "Path", package: "path"),
                .product(name: "Path Foundation Integration", package: "path"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Signal", package: "signal"),
            ]
        ),
        .target(
            name: "Motion Cache",
            dependencies: [
                .target(name: "Motion"),
                .product(name: "Raster CoreGraphics", package: "raster"),
            ]
        ),
        .target(
            name: "Motion Window",
            dependencies: [
                .target(name: "Motion"),
                .product(name: "Raster CoreGraphics", package: "raster"),
                .product(name: "Clock Interposed", package: "clock-interposed"),
                .product(name: "Executors", package: "executors"),
            ]
        ),
        .target(
            name: "Motion Preview",
            dependencies: [
                .target(name: "Motion"),
                .product(name: "Formatter", package: "formatter"),
                .product(name: "Raster CoreGraphics", package: "raster", condition: .when(platforms: [.macOS])),
            ]
        ),
        .executableTarget(
            name: "Motion Fixture",
            dependencies: [
                .target(name: "Motion"),
                .target(name: "Motion Cache"),
                .product(name: "Clock Interposed", package: "clock-interposed"),
                .target(name: "Motion Window"),
            ],
            path: "Tests/Motion Fixture"
        ),
        .testTarget(
            name: "Motion Tests",
            dependencies: [
                .product(name: "Lock", package: "lock"),
                .target(name: "Motion"),
                .product(name: "Byte", package: "byte"),
                .product(name: "FIPS 180-4", package: "fips-180-4"),
                .product(name: "Rational", package: "rational"),
                .product(name: "Raster", package: "raster"),
                .product(name: "Level", package: "level"),
            ]
        ),
        .testTarget(
            name: "Motion Picture Tests",
            dependencies: [
                .product(name: "Lock", package: "lock"),
                .product(name: "Test Apple", package: "test-apple"),
                .product(name: "Path", package: "path"),
                .product(name: "Path Foundation Integration", package: "path"),
                .target(name: "Motion"),
                .target(name: "Motion Picture"),
                .target(name: "Motion Encoding"),
                .product(name: "Picture", package: "picture"),
                .product(name: "Picture CPU", package: "picture"),
                .product(name: "Picture Drawing", package: "picture"),
                .product(name: "Picture Store", package: "picture"),
                .product(name: "File Cache", package: "file-cache"),
                .product(name: "File System", package: "file-system"),
                .product(name: "RFC 1951", package: "ietf-rfc-1951"),
                .product(name: "Witnesses", package: "witnesses"),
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
            name: "Motion Encoding Tests",
            dependencies: [
                .product(name: "Lock", package: "lock"),
                .product(name: "Test Apple", package: "test-apple"),
                .product(name: "Executors", package: "executors"),
                .product(name: "Clock Concurrency", package: "clock"),
                .product(name: "Path", package: "path"),
                .product(name: "Path Foundation Integration", package: "path"),
                .target(name: "Motion"),
                .target(name: "Motion Encoding"),
                .product(name: "Raster CoreGraphics", package: "raster"),
                .product(name: "Signal", package: "signal"),
                .product(name: "ITU-T H 273", package: "itu-t-h-273"),
            ]
        ),
        .testTarget(
            name: "Motion Cache Tests",
            dependencies: [
                .product(name: "Test Apple", package: "test-apple"),
                .target(name: "Motion"),
                .target(name: "Motion Cache"),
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
            name: "Motion Window Tests",
            dependencies: [
                .product(name: "Test Apple", package: "test-apple"),
                .product(name: "Clock Interposed Interposition", package: "clock-interposed"),
                .product(name: "Clock Interposed", package: "clock-interposed"),
                .target(name: "Motion"),
                .target(name: "Motion Window"),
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
                .product(name: "Witnesses", package: "witnesses"),
                .product(name: "Timeline", package: "timeline", condition: .when(traits: ["Timeline"])),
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
                .target(name: "Motion Encoding", condition: .when(platforms: [.macOS, .iOS, .tvOS, .visionOS])),
                .product(name: "Picture Metal", package: "picture", condition: .when(platforms: [.macOS, .iOS, .tvOS, .visionOS])),
                .product(name: "Picture Store", package: "picture"),
                .product(name: "File Cache", package: "file-cache"),
                .product(name: "Thread Pool", package: "thread"),
                .product(name: "Hash Table Primitive", package: "hash-table"),
            ],
            path: "Sources/Motion Reel Metal"
        ),
        .testTarget(
            name: "Motion Reel Tests",
            dependencies: [
                .product(name: "Lock", package: "lock"),
                .product(name: "Picture Drawing", package: "picture"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Path", package: "path"),
                .product(name: "Path Foundation Integration", package: "path"),
                .target(name: "Motion"),
                .target(name: "Motion Reel"),
                .target(name: "Motion Picture"),
                .target(name: "Motion Take File"),
                .target(name: "Motion Encoding"),
                .target(name: "Motion Reel Metal", condition: .when(platforms: [.macOS, .iOS, .tvOS, .visionOS])),
                .product(name: "Picture", package: "picture"),
                .product(name: "Picture Coder", package: "picture"),
                .product(name: "Picture CPU", package: "picture"),
                .product(name: "Picture Metal", package: "picture", condition: .when(platforms: [.macOS, .iOS, .tvOS, .visionOS])),
                .product(name: "Picture PNG", package: "picture"),
                .product(name: "Timeline", package: "timeline", condition: .when(traits: ["Timeline"])),
                .product(name: "Picture Store", package: "picture"),
                .product(name: "File Cache", package: "file-cache"),
                .product(name: "File System", package: "file-system"),
                .product(name: "Test Apple", package: "test-apple"),
                .product(name: "RFC 1951", package: "ietf-rfc-1951"),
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

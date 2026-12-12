// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Postbar",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Postbar", targets: ["Postbar"])
    ],
    targets: [
        .target(
            name: "PostbarKit",
            path: "Sources/PostbarKit",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "Postbar",
            dependencies: ["PostbarKit"],
            path: "Sources/Postbar",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "PostbarTests",
            dependencies: ["PostbarKit"],
            path: "Tests/PostbarTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)

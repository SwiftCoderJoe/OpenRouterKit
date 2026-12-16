// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "OpenRouterKit",
    platforms: [
        .iOS(.v27), .macOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)
    ],
    products: [
        .library(name: "OpenRouterKit", targets: ["OpenRouterKit"])
    ],
    targets: [
        .target(name: "OpenRouterKit"),
        .testTarget(name: "OpenRouterKitTests", dependencies: ["OpenRouterKit"])
    ]
)

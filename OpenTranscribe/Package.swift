// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "OpenTranscribe",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "OpenTranscribe",
            targets: ["OpenTranscribe"]
        )
    ],
    dependencies: [
        .package(
            url: "https://github.com/argmaxinc/WhisperKit.git",
            from: "0.15.0"
        )
    ],
    targets: [
        .executableTarget(
            name: "OpenTranscribe",
            dependencies: [
                .product(name: "WhisperKit", package: "WhisperKit")
            ]
        )
    ]
)

// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OpenSound",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "OpenSound",
            path: "Sources/OpenSound"
        )
    ],
    swiftLanguageModes: [.v5]
)

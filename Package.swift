// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OpenSound",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "OpenSound",
            path: "Sources/OpenSound"
        )
    ]
)

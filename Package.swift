// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Diver",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Diver",
            path: "Sources/Diver"
        )
    ]
)

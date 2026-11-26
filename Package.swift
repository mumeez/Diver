// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Diver",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "Diver", targets: ["Diver"]),
        .library(name: "DiverCore", targets: ["DiverCore"])
    ],
    targets: [
        .target(
            name: "DiverCore",
            resources: [.copy("Themes")]
        ),
        .executableTarget(
            name: "Diver",
            dependencies: ["DiverCore"]
        ),
        .testTarget(
            name: "DiverTests",
            dependencies: ["DiverCore", "Diver"]
        )
    ]
)

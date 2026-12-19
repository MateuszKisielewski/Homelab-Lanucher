// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HomelabLauncher",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "HomelabLauncher",
            path: "Sources/HomelabLauncher",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)

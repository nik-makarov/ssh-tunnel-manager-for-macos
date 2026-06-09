// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "SSHTunnelManager",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "SSHTunnelManager",
            path: "Sources/SSHTunnelManager",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "SSHTunnelManagerTests",
            dependencies: ["SSHTunnelManager"],
            path: "Tests/SSHTunnelManagerTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)

// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AgentNotificationAdapter",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.3.0"),
        .package(url: "https://github.com/swiftlang/swift-subprocess", from: "0.3.0"),
    ],
    targets: [
        .executableTarget(
            name: "agent-notification-adapter",
            dependencies: [
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
                .product(name: "Subprocess", package: "swift-subprocess"),
            ],
            path: "Sources/AgentNotificationAdapter"
        ),
    ]
)

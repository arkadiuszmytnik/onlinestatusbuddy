// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OnlineStatusBuddy",
    platforms: [.macOS(.v14)],
    targets: [
        // Pure logic: when to move the pointer, the schedule, and what is a newer release. Knows nothing of macOS.
        .target(name: "StatusCore"),
        // The menu bar app. Everything it asks of macOS to keep the status goes through one struct of closures, `Mac`.
        .executableTarget(name: "OnlineStatusBuddy", dependencies: ["StatusCore"]),
        .testTarget(name: "StatusCoreTests", dependencies: ["StatusCore"]),
        .testTarget(name: "OnlineStatusBuddyTests", dependencies: ["OnlineStatusBuddy", "StatusCore"]),
    ]
)

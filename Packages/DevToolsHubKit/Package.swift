// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DevToolsHubKit",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "Core", targets: ["Core"]),
        .library(name: "DevTools", targets: ["DevTools"]),
    ],
    targets: [
        .target(name: "Core"),
        .target(name: "DevTools", resources: [.copy("Resources/formatters.js"), .copy("Resources/ThirdPartyNotices.txt")]),
        .testTarget(name: "CoreTests", dependencies: ["Core"]),
        .testTarget(name: "DevToolsTests", dependencies: ["DevTools"]),
    ]
)

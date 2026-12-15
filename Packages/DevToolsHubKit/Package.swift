// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DevToolsHubKit",
    platforms: [.macOS(.v15)],
    products: [.library(name: "Core", targets: ["Core"])],
    targets: [
        .target(name: "Core"),
        .testTarget(name: "CoreTests", dependencies: ["Core"]),
    ]
)

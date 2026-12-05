// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "HandOverCore",
    platforms: [.macOS("15.0"), .iOS("18.0")],
    products: [.library(name: "HandOverCore", targets: ["HandOverCore"])],
    targets: [
        .target(name: "HandOverCore"),
        .testTarget(name: "HandOverCoreTests", dependencies: ["HandOverCore"]),
    ]
)

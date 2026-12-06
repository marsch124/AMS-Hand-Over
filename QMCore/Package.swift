// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "QuickMarkCore",
    platforms: [.macOS("15.0")],
    products: [.library(name: "QuickMarkCore", targets: ["QuickMarkCore"])],
    targets: [
        .target(name: "QuickMarkCore"),
        .testTarget(name: "QuickMarkCoreTests", dependencies: ["QuickMarkCore"]),
    ]
)

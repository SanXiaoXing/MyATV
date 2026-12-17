// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DouTV",
    platforms: [.tvOS(.v18)],
    products: [.library(name: "DouTV", targets: ["DouTV"])],
    dependencies: [
        .package(path: "../DouTVCore"),
        .package(path: "../AppleTVWebViewKit")
    ],
    targets: [
        .target(name: "DouTV", dependencies: ["DouTVCore", "AppleTVWebViewKit"], path: "Sources"),
        .testTarget(name: "DouTVTests", dependencies: ["DouTV", "DouTVCore"], path: "Tests")
    ],
    swiftLanguageModes: [.v5]
)

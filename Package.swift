// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "Browsify",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .library(name: "BrowsifyKernel", targets: ["BrowsifyKernel"]),
    ],
    targets: [
        .target(name: "BrowsifyKernel"),
        .testTarget(
            name: "BrowsifyKernelTests",
            dependencies: ["BrowsifyKernel"]
        ),
    ]
)

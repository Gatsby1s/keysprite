// swift-tools-version: 6.1
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "KeySpriteMac",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .executable(
            name: "KeySpriteMac",
            targets: ["KeySpriteMac"]
        ),
    ],
    targets: [
        .executableTarget(
            name: "KeySpriteMac",
            linkerSettings: [
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon"),
            ]
        ),
        .testTarget(
            name: "KeySpriteMacTests",
            dependencies: ["KeySpriteMac"]
        ),
    ]
)

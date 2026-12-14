// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "NetProbe",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "NetProbe", targets: ["NetProbe"])
    ],
    targets: [
        .executableTarget(
            name: "NetProbe",
            path: ".",
            exclude: [".git", ".codex", ".build", "dist", "docs", "script"],
            sources: ["App", "Models", "Services", "Stores", "Support", "Views"],
            linkerSettings: [.linkedFramework("Charts")]
        ),
        .testTarget(
            name: "NetProbeTests",
            dependencies: ["NetProbe"],
            path: "Tests/NetProbeTests"
        )
    ]
)

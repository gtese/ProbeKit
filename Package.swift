// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "NetProbe",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "NetProbe", targets: ["NetProbe"]),
        .library(name: "NetProbeCore", targets: ["NetProbeCore"]),
        .executable(name: "NetProbeTestRunner", targets: ["NetProbeTestRunner"])
    ],
    targets: [
        .target(
            name: "NetProbeCore",
            path: "Core"
        ),
        .executableTarget(
            name: "NetProbe",
            dependencies: ["NetProbeCore"],
            path: ".",
            exclude: [".git", ".codex", ".build", "Core", "dist", "docs", "README.md", "script", "Tests"],
            sources: ["App", "Views"],
            linkerSettings: [.linkedFramework("Charts")]
        ),
        .executableTarget(
            name: "NetProbeTestRunner",
            dependencies: ["NetProbeCore"],
            path: "Tests/NetProbeTestRunner"
        )
    ]
)

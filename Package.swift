// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MacNetworkTool",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "MacNetworkTool", targets: ["MacNetworkTool"]),
        .library(name: "MacNetworkToolCore", targets: ["MacNetworkToolCore"]),
        .executable(name: "MacNetworkToolTestRunner", targets: ["MacNetworkToolTestRunner"])
    ],
    targets: [
        .target(
            name: "MacNetworkToolCore",
            path: "Core"
        ),
        .executableTarget(
            name: "MacNetworkTool",
            dependencies: ["MacNetworkToolCore"],
            path: ".",
            exclude: [".git", ".circleci", ".codex", ".build", "Core", "dist", "docs", "README.md", "script", "Tests"],
            sources: ["App", "Views"],
            linkerSettings: [.linkedFramework("Charts")]
        ),
        .executableTarget(
            name: "MacNetworkToolTestRunner",
            dependencies: ["MacNetworkToolCore"],
            path: "Tests/MacNetworkToolTestRunner"
        )
    ]
)

// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "ProbeKit",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "ProbeKit", targets: ["ProbeKit"]),
        .library(name: "ProbeKitCore", targets: ["ProbeKitCore"]),
        .executable(name: "ProbeKitTestRunner", targets: ["ProbeKitTestRunner"])
    ],
    targets: [
        .target(
            name: "ProbeKitCore",
            path: "Core"
        ),
        .executableTarget(
            name: "ProbeKit",
            dependencies: ["ProbeKitCore"],
            path: ".",
            exclude: [".git", ".circleci", ".codex", ".build", "Core", "dist", "docs", "README.md", "script", "Tests"],
            sources: ["App", "Views"],
            linkerSettings: [.linkedFramework("Charts")]
        ),
        .executableTarget(
            name: "ProbeKitTestRunner",
            dependencies: ["ProbeKitCore"],
            path: "Tests/ProbeKitTestRunner"
        )
    ]
)

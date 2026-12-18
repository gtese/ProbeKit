# ProbeKit Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deliver a native macOS network diagnostics app for Ping, TCP/UDP ports, traceroute, default routing, and local interfaces.

**Architecture:** SwiftUI views observe one explicit `ProbeKitModel`. Pure parsers and validation models sit behind narrow services that invoke system tools or POSIX sockets, making all result classification deterministic and testable.

**Tech Stack:** Swift 6, SwiftPM, SwiftUI, Charts, Foundation Process, Darwin sockets, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-14-probekit-design.md`

## Global Constraints

- Minimum macOS version is 14.
- No third-party runtime dependencies.
- Port input is limited to 256 expanded ports.
- Real network tests only target loopback addresses.
- All parsers and state transitions begin with a failing test.
- Run tests with `swift package clean && swift test --enable-experimental-prebuilts --jobs 1`.
- Avoid SwiftUI `@State` and `@Environment(Type.self)` macros because the local Command Line Tools toolchain omits SwiftUI macro plugins.

### Task 1: Package and launch loop

**Files:** `Package.swift`, `App/ProbeKitApp.swift`, `App/AppDelegate.swift`, `App/AppServices.swift`, `script/build_and_run.sh`, `script/test.sh`, `.codex/environments/environment.toml`, `.gitignore`

- [ ] Create executable `ProbeKit` and test target `ProbeKitTests`.
- [ ] Create staged app script for bundle ID `com.linyiyao.ProbeKit`.
- [ ] Add one Codex Run action pointing to `./script/build_and_run.sh`.
- [ ] Build and launch with `./script/build_and_run.sh --verify`.
- [ ] Commit `feat: scaffold native ProbeKit app`.

### Task 2: Ping parsing

**Files:** `Models/PingResult.swift`, `Services/PingParser.swift`, `Tests/ProbeKitTests/AllTests.swift`

- [ ] Write tests from literal macOS ping output:

```swift
@Test func parsesSamplesAndSummary() {
    let result = PingParser.parse("""
    64 bytes from 127.0.0.1: icmp_seq=0 ttl=64 time=0.071 ms
    round-trip min/avg/max/stddev = 0.071/0.071/0.071/0.000 ms
    """)
    #expect(result.samples.first?.milliseconds == 0.071)
    #expect(result.summary?.average == 0.071)
}
```

- [ ] Watch the test fail because `PingParser` is missing.
- [ ] Implement structs `PingSample`, `PingSummary`, `PingResult` and line-based parser with regex literals.
- [ ] Run the Ping tests and commit `feat: parse ping latency and packet loss`.

### Task 3: Route and interface parsing

**Files:** `Models/RouteResult.swift`, `Services/TracerouteParser.swift`, `Services/DefaultRouteParser.swift`, `Tests/ProbeKitTests/AllTests.swift`

- [ ] Write failing tests for `1 192.168.9.1 1.234 ms`, `* * *`, and route fields `gateway`, `interface`, `mtu`.
- [ ] Implement `RouteHop` and `DefaultRoute`.
- [ ] Run targeted tests and commit `feat: parse routing diagnostics`.

### Task 4: Port input validation and socket probes

**Files:** `Models/PortProbeResult.swift`, `Services/PortSpecParser.swift`, `Services/SocketProbeService.swift`, `Tests/ProbeKitTests/AllTests.swift`

- [ ] Write failing tests for `"22,80,8000-8002"`, deduplication, zero/65536 rejection, and max-256 limit.
- [ ] Implement `PortSpecParser.parse(_:) -> Result<[UInt16], PortSpecError>`.
- [ ] Add failing tests for result labels that distinguish UDP response, unreachable, no response, and failure.
- [ ] Implement non-blocking POSIX TCP connect and UDP send/poll.
- [ ] Run tests and commit `feat: probe TCP and UDP services`.

### Task 5: Process services and app model

**Files:** `Services/CommandRunner.swift`, `Services/PingService.swift`, `Services/TracerouteService.swift`, `Services/InterfaceService.swift`, `Stores/ProbeKitModel.swift`, `Tests/ProbeKitTests/AllTests.swift`

- [ ] Write failing model tests for invalid host, invalid ports, successful Ping state update, and result retention when switching tools.
- [ ] Implement cancellable `Process` execution and services.
- [ ] Implement `@Observable @MainActor ProbeKitModel` with host, tool selection, run/cancel, and independent result sections.
- [ ] Run tests and commit `feat: coordinate live network diagnostics`.

### Task 6: Native SwiftUI dashboard

**Files:** `Models/DiagnosticTool.swift`, `Views/MainWindowView.swift`, `Views/SidebarView.swift`, `Views/HeaderView.swift`, `Views/PingView.swift`, `Views/PortsView.swift`, `Views/RouteView.swift`, `Views/InterfacesView.swift`, `Views/SharedViews.swift`

- [ ] Implement `NavigationSplitView` sidebar and shared target/run header.
- [ ] Implement Ping summary cards, latency `Chart`, sample list, and raw output.
- [ ] Implement TCP/UDP port results with explicit UDP semantics.
- [ ] Implement gateway card, traceroute timeline, and interface grid.
- [ ] Build, launch, inspect a self-rendered window snapshot, and fix clipping.
- [ ] Commit `feat: build network diagnostics dashboard`.

### Task 7: Integration docs and verification

**Files:** `README.md`

- [ ] Smoke-test Ping, TCP, and default route against 127.0.0.1.
- [ ] Run the full test suite, build, staged launch, signature, and plist checks.
- [ ] Document features, UDP semantics, build commands, and limitations.
- [ ] Commit `docs: document ProbeKit usage and limitations`.


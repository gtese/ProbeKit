# Mac Network Tool 1.0 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deliver Mac Network Tool 1.0.0 with bilingual UI, author metadata, public IP lookup, DNS resolution with cache-bypassing long observation, free IP geolocation, and CircleCI validation.

**Architecture:** Keep the existing SwiftUI/AppKit + SwiftPM structure. Rename the executable, library and model mechanically; centralize bilingual strings in a lightweight `L10n` helper; add narrow Core services and inject them through `DiagnosticsClient`; keep external network requests isolated behind parsers and fixtures.

**Tech Stack:** Swift 6, SwiftUI, Charts, Foundation/URLSession, POSIX sockets, macOS system `ping`, `traceroute`, `route`, `whois`, `dig`; CircleCI macOS executor.

**Spec:** `docs/superpowers/specs/2026-12-14-netprobe-design.md`

## Global Constraints

- Minimum macOS 14, Apple Silicon arm64 release artifact.
- No third-party runtime dependencies.
- Preserve existing untracked WeChat promotional files.
- Version `1.0.0`, build number `10`.
- Release tag and GitHub Release `v1.0.0`.

### Task 1: Rename project and bundle

**Files:** `Package.swift`, `App/`, `Core/`, `Views/`, `Tests/`, `script/`

- [ ] Rename Swift products to `MacNetworkTool`, `MacNetworkToolCore`, `MacNetworkToolTestRunner`.
- [ ] Update all imports and model type references to `MacNetworkToolCore` / `MacNetworkToolModel`.
- [ ] Stage `dist/Mac Network Tool.app` with executable `MacNetworkTool`, bundle ID `com.linyiyao.MacNetworkTool`, display name `Mac Network Tool`.
- [ ] Run tests with `./script/test.sh`.

### Task 2: Bilingual UI and author metadata

**Files:** `Core/Services/L10n.swift`, `Core/Stores/MacNetworkToolModel.swift`, `Views/SidebarView.swift`, `Views/`, `Core/Models/`, `Core/Services/`

- [ ] Add `AppLanguage` (`chinese`, `english`) and `L10n.t(zh,en)` backed by `UserDefaults`.
- [ ] Add language picker in sidebar; force detail re-render through language ID.
- [ ] Translate navigation, controls, empty states, status labels, validation and result summaries.
- [ ] Add author footer `作者 Linyiyao / Author Linyiyao`, version and GitHub link; add Info.plist copyright.
- [ ] Add localization tests for Chinese/English selection.

### Task 3: Public IP in local network

**Files:** `Core/Models/PublicIPResult.swift`, `Core/Services/PublicIPService.swift`, `Core/Services/DiagnosticsClient.swift`, `Core/Stores/MacNetworkToolModel.swift`, `Views/InterfacesView.swift`

- [ ] Fetch public IP via HTTPS `api.ipify.org`, fallback `api64.ipify.org`; classify IPv4/IPv6.
- [ ] Run interface and public-IP fetches concurrently in `loadInterfaces`.
- [ ] Show public IP card, provider, copy action, and non-blocking failure message.
- [ ] Test JSON parsing, IP classification, and model update with fixtures.

### Task 4: DNS lookup and uncached long observation

**Files:** `Core/Models/DNSLookupResult.swift`, `Core/Services/DNSLookupService.swift`, `Views/DNSLookupView.swift`

- [ ] Parse `/usr/bin/dig +noall +answer` output for A, AAAA, CNAME, MX, NS, TXT.
- [ ] Normal lookup queries system resolver through `/usr/bin/dig`.
- [ ] Cache-exclusion mode discovers zone NS via `dig`, resolves NS addresses, then queries authoritative servers with `RD=0`, random query ID and randomized 0x20 casing.
- [ ] Optional long observation repeats for 30s / 5m / 30m at 5s intervals, records changes and query count, and can be cancelled.
- [ ] Test wire parser fixtures, authoritative node selection, model observation and cancellation.

### Task 5: Free IP geolocation

**Files:** `Core/Models/GeoIPResult.swift`, `Core/Services/GeoIPService.swift`, `Views/GeoIPView.swift`

- [ ] Query free no-key HTTPS engines `ipwho.is`, fallback `ipapi.co`.
- [ ] Parse country/region/city/ISP/ASN/organization/coordinates/timezone and provider.
- [ ] Add dedicated sidebar page with empty IP = current public IP, copy summary, privacy note and provider failover.
- [ ] Test JSON fixtures and model state.

### Task 6: CircleCI, documentation, 1.0 release

**Files:** `.circleci/config.yml`, `README.md`, `script/build_and_run.sh`, `docs/`

- [ ] Add CircleCI macOS job running `./script/test.sh`, `swift build`, packaging and checksum.
- [ ] Update README for Mac Network Tool, Linyiyao, bilingual UI, public IP, DNS, geolocation and 1.0 screenshots/features.
- [ ] Run full tests, release build, app launch, codesign/plist and CircleCI YAML validation.
- [ ] Commit, tag `v1.0.0`, push and upload release asset; re-download and verify checksum.

import AppKit
import MacNetworkToolCore
import SwiftUI

struct DNSLookupView: View {
    let model: MacNetworkToolModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                controls

                if let error = model.dnsError {
                    ErrorBanner(message: error)
                }
                if let error = model.interactionError {
                    ErrorBanner(message: error)
                }

                if let result = model.dnsResult {
                    resultHeader(result)
                    if model.dnsWatchEnabled || model.dnsObservations.count > 1 {
                        observationTimeline
                    }
                    recordsCard(result.records)
                } else if model.isRunning, model.activeTool == .dns {
                    VStack(spacing: 14) {
                        ProgressView()
                            .controlSize(.large)
                        Text(
                            L10n.t(
                                "正在解析 \(model.targetHost)",
                                "Resolving \(model.targetHost)"
                            )
                        )
                        .font(.headline)
                        Text(
                            L10n.t(
                                "正在查询 A、AAAA、CNAME、MX、NS、TXT 记录…",
                                "Querying A, AAAA, CNAME, MX, NS and TXT records…"
                            )
                        )
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 340)
                    .surfaceCard()
                } else {
                    EmptyProbeView(
                        systemImage: "text.magnifyingglass",
                        title: L10n.t("域名解析与缓存排除", "DNS lookup and cache bypass"),
                        detail: L10n.t(
                            "在右上角输入域名。标准递归便于快速查看记录；权威直连直接询问该域名的 NS，避免递归 DNS 缓存，适合长时间观测记录变化。",
                            "Enter a domain in the upper-right field. Recursive mode is fast; authoritative mode asks the domain's nameservers directly to avoid recursive caches and watch for changes."
                        )
                    )
                    .frame(minHeight: 380)
                }
            }
            .padding(24)
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 14) {
                Label(
                    L10n.t("DNS 查询方式", "DNS Query Mode"),
                    systemImage: "text.magnifyingglass"
                )
                .font(.callout.weight(.semibold))
                Spacer()
                Picker(
                    "DNS mode",
                    selection: Binding(
                        get: { model.dnsMode },
                        set: { model.dnsMode = $0 }
                    )
                ) {
                    ForEach(DNSLookupMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 320)
                .disabled(model.dnsWatchEnabled)
            }

            Divider()

            HStack(spacing: 14) {
                Toggle(
                    L10n.t("长时间观测（排除递归缓存）", "Long observation (bypass recursive cache)"),
                    isOn: Binding(
                        get: { model.dnsWatchEnabled },
                        set: { enabled in
                            model.dnsWatchEnabled = enabled
                            model.dnsMode = enabled ? .authoritative : .normal
                        }
                    )
                )
                .toggleStyle(.switch)
                .disabled(model.isRunning)

                if model.dnsWatchEnabled {
                    Picker(
                        "Duration",
                        selection: Binding(
                            get: { model.dnsWatchDuration },
                            set: { model.dnsWatchDuration = $0 }
                        )
                    ) {
                        ForEach(DNSWatchDuration.allCases) { duration in
                            Text(duration.title).tag(duration)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 250)
                    .disabled(model.isRunning)
                    Text(L10n.t("每 5 秒查询", "Every 5 seconds"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "info.circle")
                    .foregroundStyle(.blue)
                Text(controlExplanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding(15)
        .surfaceCard()
    }

    private var controlExplanation: String {
        if model.dnsWatchEnabled {
            return L10n.t(
                "观测期间自动发现域名权威 NS，直接向权威服务器发送非递归查询，并随机化查询 ID 与域名大小写，绕过递归 DNS 缓存；发现记录变化会标记出来。",
                "Discovers authoritative nameservers, sends non-recursive queries directly with randomized IDs and 0x20 name casing to bypass recursive caches, and marks record changes over time."
            )
        }
        if model.dnsMode == .authoritative {
            return L10n.t(
                "直接查询该域名的权威 NS，不经过递归解析器缓存。",
                "Queries the domain's authoritative nameservers directly instead of a recursive cache."
            )
        }
        return L10n.t(
            "通过系统解析器查询 A、AAAA、CNAME、MX、NS、TXT；速度较快，但可能命中本地或运营商缓存。",
            "Uses the system resolver for A, AAAA, CNAME, MX, NS and TXT. Fast, but results may come from local or ISP caches."
        )
    }

    private func resultHeader(_ result: DNSLookupResult) -> some View {
        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color.mint.opacity(0.14))
                Image(systemName: "text.magnifyingglass")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.mint)
            }
            .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(result.domain)
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                    Text(result.mode.title)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.mint.opacity(0.11), in: Capsule())
                }
                HStack(spacing: 12) {
                    Text(
                        result.servers.isEmpty
                            ? L10n.t("系统递归解析器", "System recursive resolver")
                            : L10n.t(
                                "权威服务器 \(result.servers.joined(separator: ", "))",
                                "Authoritative \(result.servers.joined(separator: ", "))"
                            )
                    )
                    Text(String(format: "%.0f ms", result.durationMilliseconds))
                    Text("\(result.records.count) " + L10n.t("条记录", "records"))
                    if model.isRunning, model.activeTool == .dns {
                        Label(L10n.t("观测中", "Observing"), systemImage: "record.circle")
                            .foregroundStyle(.orange)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                copyRecords(result.records)
            } label: {
                Label(L10n.t("复制记录", "Copy Records"), systemImage: "doc.on.doc")
            }
            .buttonStyle(.bordered)
        }
        .padding(15)
        .surfaceCard()
    }

    private var observationTimeline: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(L10n.t("长时观测记录", "Observation Timeline"))
                    .font(.headline)
                Spacer()
                Text(
                    L10n.t(
                        "已查询 \(model.dnsObservations.count) 次",
                        "\(model.dnsObservations.count) queries"
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.bottom, 8)

            ForEach(Array(model.dnsObservations.enumerated()), id: \.element.id) { index, observation in
                if index > 0 {
                    Divider()
                }
                HStack(spacing: 12) {
                    Circle()
                        .fill(observation.changed ? Color.orange : Color.green)
                        .frame(width: 8, height: 8)
                    Text("#\(observation.index)")
                        .font(.caption.monospaced().weight(.semibold))
                        .frame(width: 38, alignment: .leading)
                    Text(observation.timestamp.formatted(date: .omitted, time: .standard))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text("\(observation.records.count) " + L10n.t("条记录", "records"))
                        .font(.caption)
                    if observation.changed {
                        Text(L10n.t("记录发生变化", "Records changed"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                    }
                    Spacer()
                    Text(String(format: "%.0f ms", observation.durationMilliseconds))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 8)
            }
        }
        .padding(15)
        .surfaceCard()
    }

    private func recordsCard(_ records: [DNSRecord]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.t("解析记录", "DNS Records"))
                .font(.headline)

            if records.isEmpty {
                Text(L10n.t("未返回任何记录。", "No records were returned."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 12)
            } else {
                ForEach(DNSRecordType.allCases) { type in
                    let typed = records.filter { $0.type == type }
                    if !typed.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(type.rawValue)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.mint)
                            ForEach(typed) { record in
                                HStack(alignment: .top, spacing: 10) {
                                    Text(record.value)
                                        .font(.system(.callout, design: .monospaced))
                                        .textSelection(.enabled)
                                    Spacer()
                                    Text("TTL \(record.ttl)")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                .padding(9)
                                .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 7))
                            }
                        }
                    }
                }
            }
        }
        .padding(15)
        .surfaceCard()
    }

    private func copyRecords(_ records: [DNSRecord]) {
        let text = records
            .map { "\($0.name)\t\($0.ttl)\tIN\t\($0.type.rawValue)\t\($0.value)" }
            .joined(separator: "\n")
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}

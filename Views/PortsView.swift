import AppKit
import MacNetworkToolCore
import SwiftUI

struct PortsView: View {
    let model: MacNetworkToolModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                controls
                semanticsNote

                if let error = model.portError {
                    ErrorBanner(message: error)
                }
                if let error = model.interactionError {
                    ErrorBanner(message: error)
                }

                if model.portActivity == .scan {
                    progressCard
                    if !model.portResults.isEmpty {
                        resultSummary
                        resultList
                    }
                } else if !model.portResults.isEmpty {
                    resultSummary
                    resultList
                } else if completedWithoutResults {
                    EmptyProbeView(
                        systemImage: "checkmark.shield",
                        title: completedEmptyTitle,
                        detail: completedEmptyDetail
                    )
                    .frame(minHeight: 320)
                } else {
                    EmptyProbeView(
                        systemImage: "network",
                        title: "检查端口可达性",
                        detail: "选择探测范围后开始。全端口扫描会实时显示进度，只列出检测到的端口。"
                    )
                    .frame(minHeight: 350)
                }
            }
            .padding(24)
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 14) {
                Picker(
                    "协议",
                    selection: Binding(
                        get: { model.transport },
                        set: { model.transport = $0 }
                    )
                ) {
                    ForEach(TransportProtocol.allCases) { transport in
                        Text(transport.rawValue).tag(transport)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 130)

                Divider()
                    .frame(height: 22)

                Picker(
                    "端口范围",
                    selection: Binding(
                        get: { model.portMode },
                        set: { model.portMode = $0 }
                    )
                ) {
                    ForEach(PortScanMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            if model.portMode == .custom {
                HStack(spacing: 10) {
                    Image(systemName: "keyboard")
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("端口列表或范围")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        TextField(
                            "22,80,443,8000-8010",
                            text: Binding(
                                get: { model.portSpec },
                                set: { model.portSpec = $0 }
                            )
                        )
                        .textFieldStyle(.plain)
                        .font(.system(.body, design: .monospaced))
                        .onSubmit {
                            model.startSelected()
                        }
                    }
                    Spacer()
                    Text("最多 256 个")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(10)
                .background {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                }
            } else {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: model.portMode.systemImage)
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 20)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(modeExplanation)
                            .font(.callout)
                        Text(presetSummary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer()
                }
            }
        }
        .padding(14)
        .surfaceCard()
    }

    private var serviceAuthCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.accentColor.opacity(0.11))
                    Image(systemName: "person.badge.key.fill")
                        .foregroundStyle(Color.accentColor)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text("登录认证检测")
                        .font(.headline)
                    Text("验证常见服务是否接受指定账号；凭据仅保存在当前运行内存中。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if model.portActivity == .serviceAuth {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("服务")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Picker(
                        "服务",
                        selection: Binding(
                            get: { model.serviceAuthService },
                            set: { model.selectAuthenticatedService($0) }
                        )
                    ) {
                        ForEach(AuthenticatedService.allCases) { service in
                            Text(service.rawValue).tag(service)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("端口")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField(
                        "端口",
                        text: Binding(
                            get: { String(model.serviceAuthPort) },
                            set: { model.serviceAuthPort = Int($0) ?? 0 }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .frame(width: 78)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("连接安全")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Picker(
                        "连接安全",
                        selection: Binding(
                            get: { model.serviceAuthSecurity },
                            set: { model.serviceAuthSecurity = $0 }
                        )
                    ) {
                        ForEach(ServiceSecurityPolicy.allCases) { security in
                            Text(security.title).tag(security)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(width: 142)
                }
            }

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("用户名 / Bind DN")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField(
                        model.serviceAuthService.usernamePlaceholder,
                        text: Binding(
                            get: { model.serviceAuthUsername },
                            set: { model.serviceAuthUsername = $0 }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("密码")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        SecureField(
                            "协议密码",
                            text: Binding(
                                get: { model.serviceAuthPassword },
                                set: { model.serviceAuthPassword = $0 }
                            )
                        )
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))

                        Button {
                            model.clearServiceAuthPassword()
                        } label: {
                            Image(systemName: "xmark.circle")
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .help(L10n.t("清除密码", "Clear password"))
                    }
                }
            }

            HStack(alignment: .top, spacing: 9) {
                Image(systemName: securityIcon)
                    .foregroundStyle(securityTint)
                Text(securityExplanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Toggle(
                    "完成后清除密码",
                    isOn: Binding(
                        get: { model.serviceAuthClearsPassword },
                        set: { model.serviceAuthClearsPassword = $0 }
                    )
                )
                .toggleStyle(.checkbox)
                .font(.caption)
            }
            .padding(10)
            .background {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(securityTint.opacity(0.08))
            }

            if let error = model.serviceAuthError {
                ErrorBanner(message: error)
            }

            if let result = model.serviceAuthResult {
                serviceAuthResultView(result)
            }

            HStack {
                Text("\(model.serviceAuthService.detail) · 最长等待 15 秒")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
                Button {
                    if model.portActivity == .serviceAuth {
                        model.cancel()
                    } else {
                        model.startServiceAuth()
                    }
                } label: {
                    if model.portActivity == .serviceAuth {
                        Label("取消验证", systemImage: "stop.fill")
                    } else {
                        Label("验证登录", systemImage: "key.horizontal.fill")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(model.portActivity == .serviceAuth ? .orange : .accentColor)
                .disabled(
                    model.isRunning
                        && model.portActivity != .serviceAuth
                )
            }
        }
        .padding(15)
        .surfaceCard()
    }

    private var effectiveServiceSecurity: ServiceSecurityPolicy {
        model.serviceAuthSecurity.resolved(
            service: model.serviceAuthService,
            port: UInt16(clamping: max(model.serviceAuthPort, 0))
        )
    }

    private var securityExplanation: String {
        if model.serviceAuthService == .ldap,
           effectiveServiceSecurity == .startTLS {
            return "macOS 自带 LDAP 客户端不支持 STARTTLS。LDAP 389 可选择不加密，安全场景请使用 LDAPS 636。"
        }
        return switch effectiveServiceSecurity {
        case .none:
            "凭据会通过未加密的协议连接发送。仅在可信网络或测试环境中使用。"
        case .startTLS:
            "先建立服务连接，再要求升级到 TLS；证书验证失败时会终止检测。"
        case .implicitTLS:
            "从连接开始即使用 TLS，并验证服务器证书。"
        case .automatic:
            "自动选择连接安全模式。"
        }
    }

    private var securityIcon: String {
        effectiveServiceSecurity == .none
            || (model.serviceAuthService == .ldap
                && effectiveServiceSecurity == .startTLS)
            ? "exclamationmark.shield.fill"
            : "lock.shield.fill"
    }

    private var securityTint: Color {
        effectiveServiceSecurity == .none
            || (model.serviceAuthService == .ldap
                && effectiveServiceSecurity == .startTLS)
            ? .orange
            : .green
    }

    private func serviceAuthResultView(_ result: ServiceAuthResult) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: serviceAuthIcon(result.outcome))
                .foregroundStyle(serviceAuthColor(result.outcome))
                .font(.title3)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(result.outcome.title)
                        .font(.headline)
                        .foregroundStyle(serviceAuthColor(result.outcome))
                    Text(result.service.rawValue)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                }
                Text(result.detail)
                    .font(.callout)
                    .textSelection(.enabled)
                HStack(spacing: 10) {
                    Text("\(result.host):\(result.port)")
                    Text(result.security.title)
                    Text(String(format: "%.0f ms", result.durationMilliseconds))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(serviceAuthColor(result.outcome).opacity(0.08))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(serviceAuthColor(result.outcome).opacity(0.22))
        }
    }

    private func serviceAuthIcon(_ outcome: ServiceAuthOutcome) -> String {
        switch outcome {
        case .authenticated: "checkmark.shield.fill"
        case .rejected: "xmark.shield.fill"
        case .unreachable, .timeout: "network.slash"
        case .tlsFailure: "lock.trianglebadge.exclamationmark.fill"
        case .failed: "exclamationmark.triangle.fill"
        }
    }

    private func serviceAuthColor(_ outcome: ServiceAuthOutcome) -> Color {
        switch outcome {
        case .authenticated: .green
        case .rejected, .tlsFailure: .red
        case .unreachable, .timeout, .failed: .orange
        }
    }

    private var progressCard: some View {
        let total = max(model.portTargetCount, 1)
        let fraction = min(Double(model.portProgress) / Double(total), 1)
        let mode = model.lastPortMode ?? model.portMode
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                Text("正在探测 \(model.lastPortHost ?? model.targetHost)")
                    .font(.headline)
                Spacer()
                Text("\(model.portProgress) / \(model.portTargetCount)")
                    .font(.system(.callout, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: fraction)
                .progressViewStyle(.linear)
            Text(progressDescription(mode))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .surfaceCard()
    }

    private func progressDescription(_ mode: PortScanMode) -> String {
        if mode == .all {
            let found = model.portResults.count
            return L10n.t(
                "\(model.transport.rawValue) · 1–65535 · 128 并发 · 已发现 \(found) 个端口，完成后只保留检测到的结果",
                "\(model.transport.rawValue) · 1–65535 · 128 concurrent · \(found) found; only detected ports are kept"
            )
        }
        if mode == .wellKnown {
            return L10n.t(
                "\(model.transport.rawValue) · 1–1024 · 64 并发 · 扫描期间结果会陆续显示",
                "\(model.transport.rawValue) · 1–1024 · 64 concurrent · Results appear as they complete"
            )
        }
        return L10n.t(
            "\(model.transport.rawValue) · \(model.portTargetCount) 个预设端口 · 最大并发 32",
            "\(model.transport.rawValue) · \(model.portTargetCount) preset ports · up to 32 concurrent"
        )
    }

    private var modeExplanation: String {
        switch model.portMode {
        case .common:
            L10n.t("常用网络服务的一键组合，无需手动输入端口。", "A one-click set of common network services.")
        case .services:
            L10n.t("覆盖数据库、远程桌面、容器与常见基础设施服务。", "Covers databases, remote desktop, containers and common infrastructure.")
        case .wellKnown:
            L10n.t("探测 1–1024 的全部端口，并保留每个端口的探测结果。", "Probes all ports 1–1024 and keeps every result.")
        case .all:
            if model.transport == .udp {
                L10n.t("扫描 1–65535；UDP 只列出收到响应的端口，静默端口无法确认。", "Scans 1–65535. UDP only lists responding ports; silent ports remain inconclusive.")
            } else {
                L10n.t("扫描 1–65535；只列出 TCP 握手成功、确认开放的端口。", "Scans 1–65535 and lists only ports with a successful TCP handshake.")
            }
        case .custom:
            ""
        }
    }

    private var presetSummary: String {
        let definitions = PortCatalog.definitions(
            for: model.portMode,
            transport: model.transport
        )
        guard !definitions.isEmpty else {
            return model.portMode == .wellKnown
                ? "1–1024 · 共 1024 个端口"
                : "1–65535 · 共 65535 个端口"
        }
        let preview = definitions.prefix(8).map { "\($0.port) \($0.name)" }
        let suffix = definitions.count > preview.count ? " …" : ""
        return preview.joined(separator: " · ") + suffix + " · " + L10n.t("共 \(definitions.count) 个", "\(definitions.count) total")
    }

    private var completedWithoutResults: Bool {
        model.portTargetCount > 0
            && model.portProgress >= model.portTargetCount
            && model.lastPortMode != nil
    }

    private var completedEmptyTitle: String {
        model.lastPortMode == .all
            ? L10n.t("未发现可确认的端口", "No confirmed ports")
            : L10n.t("本次探测没有结果", "No results")
    }

    private var completedEmptyDetail: String {
        if model.lastPortMode == .all {
            return model.transport == .udp
                ? L10n.t("没有 UDP 服务返回数据。静默端口可能开放或被过滤，UDP 无法据此确认。", "No UDP service replied. Silent ports may be open or filtered and cannot be confirmed.")
                : L10n.t("1–65535 中没有端口完成 TCP 握手。开放但被过滤的端口也可能没有响应。", "No port completed a TCP handshake in 1–65535. Filtered open ports may not respond.")
        }
        return L10n.t("请检查目标地址、协议和端口范围后重试。", "Check the target, protocol and port range and try again.")
    }

    private var semanticsNote: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle")
                .foregroundStyle(.blue)
            Text(
                model.transport == .udp
                    ? L10n.t("UDP 会按端口发送 DNS、NTP、SNMP、STUN、TFTP、NetBIOS、mDNS、LLMNR、CoAP 协议级探测包。收到有效响应即可确认服务；其他静默协议超时仍无法区分开放与过滤。", "UDP sends protocol-specific probes for DNS, NTP, SNMP, STUN, TFTP, NetBIOS, mDNS, LLMNR and CoAP. A valid reply confirms service; silent protocols remain inconclusive.")
                    : L10n.t("TCP 握手成功表示端口正在监听；连接拒绝表示端口未开放；超时可能由防火墙过滤造成。", "TCP handshake means listening; refusal means closed; timeout may be firewall filtering.")
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.blue.opacity(0.07))
        }
    }

    private var resultSummary: some View {
        Group {
            if model.lastPortMode == .all {
                HStack(spacing: 12) {
                    MetricCard(
                        title: "扫描范围",
                        value: "\(model.portTargetCount)",
                        detail: "1–65535 · \(model.transport.rawValue)",
                        systemImage: "scope",
                        tint: .blue
                    )
                    MetricCard(
                        title: "已探测",
                        value: "\(model.portProgress)",
                        detail: model.isRunning ? "扫描进行中" : "扫描已结束",
                        systemImage: "speedometer",
                        tint: .indigo
                    )
                    MetricCard(
                        title: "发现端口",
                        value: "\(model.portResults.count)",
                        detail: "只列出检测到的端口",
                        systemImage: "checkmark.circle",
                        tint: .green
                    )
                    MetricCard(
                        title: "探测协议",
                        value: model.transport.rawValue,
                        detail: model.transport == .tcp ? "确认 TCP 开放" : "仅列出有响应 UDP",
                        systemImage: "network",
                        tint: .teal
                    )
                }
            } else {
                HStack(spacing: 12) {
                    MetricCard(
                        title: "探测目标",
                        value: "\(model.portTargetCount)",
                        detail: "\(model.transport.rawValue) 端口",
                        systemImage: "number",
                        tint: .blue
                    )
                    MetricCard(
                        title: "开放 / 响应",
                        value: "\(count(matching: ["开放", "Open", "收到响应", "Responding"]))",
                        detail: "得到明确可达结果",
                        systemImage: "checkmark.circle",
                        tint: .green
                    )
                    MetricCard(
                        title: "拒绝 / 不可达",
                        value: "\(count(matching: ["已拒绝", "Refused", "不可达", "Unreachable", "端口不可达", "Port unreachable"]))",
                        detail: "目标明确拒绝连接",
                        systemImage: "xmark.circle",
                        tint: .red
                    )
                    MetricCard(
                        title: "超时 / 无响应",
                        value: "\(count(matching: ["超时 / 过滤", "Timeout / Filtered", "无响应 / 无法确认", "No response / Inconclusive"]))",
                        detail: "需要结合协议语义判断",
                        systemImage: "clock.badge.questionmark",
                        tint: .orange
                    )
                }
            }
        }
    }

    private var resultList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(
                    model.lastPortMode == .all
                        ? L10n.t("已发现的 \(model.transport.rawValue) 端口", "Detected \(model.transport.rawValue) Ports")
                        : L10n.t("\(model.transport.rawValue) 探测结果", "\(model.transport.rawValue) Results")
                )
                    .font(.headline)
                Spacer()
                Text(model.lastPortHost ?? model.targetHost)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 10)

            LazyVStack(spacing: 0) {
                ForEach(Array(model.portResults.enumerated()), id: \.element.id) { index, result in
                    if index > 0 {
                        Divider()
                    }
                    HStack(spacing: 14) {
                        Image(systemName: icon(for: result.outcome))
                            .foregroundStyle(color(for: result.outcome))
                            .frame(width: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 7) {
                                Text("\(result.port)")
                                    .font(.system(.body, design: .monospaced).weight(.semibold))
                                if let name = serviceName(result) {
                                    Text(name)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Text(result.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 3) {
                            Text(result.outcome)
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(color(for: result.outcome))
                            if let latency = result.latencyMilliseconds {
                                Text(String(format: "%.1f ms", latency))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 11)
                }
            }
        }
        .padding(16)
        .surfaceCard()
    }

    private func count(matching outcomes: Set<String>) -> Int {
        model.portResults.filter { outcomes.contains($0.outcome) }.count
    }

    private func icon(for outcome: String) -> String {
        if ["开放", "Open", "收到响应", "Responding"].contains(outcome) {
            return "checkmark.circle.fill"
        }
        if ["已拒绝", "Refused", "不可达", "Unreachable", "端口不可达", "Port unreachable"].contains(outcome) {
            return "xmark.circle.fill"
        }
        return "clock.badge.questionmark"
    }

    private func color(for outcome: String) -> Color {
        if ["开放", "Open", "收到响应", "Responding"].contains(outcome) {
            return .green
        }
        if ["已拒绝", "Refused", "不可达", "Unreachable", "端口不可达", "Port unreachable"].contains(outcome) {
            return .red
        }
        return .orange
    }

    private func serviceName(_ result: PortProbeResult) -> String? {
        PortCatalog.serviceName(for: result.port, transport: result.transport)
    }
}

private extension PortScanMode {
    var systemImage: String {
        switch self {
        case .common: "bolt.fill"
        case .services: "shippingbox.fill"
        case .wellKnown: "list.number"
        case .all: "square.grid.3x3.fill"
        case .custom: "slider.horizontal.3"
        }
    }
}

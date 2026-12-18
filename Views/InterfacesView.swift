import AppKit
import MacNetworkToolCore
import SwiftUI

struct InterfacesView: View {
    let model: MacNetworkToolModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let error = model.interfaceError {
                    ErrorBanner(message: error)
                }
                if let error = model.publicIPError {
                    ErrorBanner(message: error)
                }

                if model.isRunning, model.activeTool == .interfaces {
                    VStack(spacing: 12) {
                        ProgressView()
                            .controlSize(.large)
                        Text(L10n.t("正在读取本机网络与公网 IP…", "Loading local network and public IP…"))
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity, minHeight: 300)
                    .surfaceCard()
                } else if model.interfaces.isEmpty {
                    EmptyProbeView(
                        systemImage: "laptopcomputer",
                        title: L10n.t("查看本机网络与公网 IP", "View local network and public IP"),
                        detail: L10n.t(
                            "点击“开始探测”读取活动 IPv4、IPv6 地址、链路状态，并通过免费 HTTPS 服务获取当前公网 IP。",
                            "Run a probe to read active IPv4/IPv6 interfaces and link state, and fetch your current public IP through a free HTTPS service."
                        )
                    )
                    .frame(minHeight: 380)
                } else {
                    if let publicIP = model.publicIPResult {
                        publicIPCard(publicIP)
                    }
                    summary
                    interfaceGrid
                }
            }
            .padding(24)
        }
    }

    private func publicIPCard(_ result: PublicIPResult) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.blue.opacity(0.12))
                Image(systemName: "globe")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(.blue)
            }
            .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(L10n.t("当前公网 IP", "Current Public IP"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(result.family.rawValue)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.1), in: Capsule())
                }
                Text(result.address)
                    .font(.system(size: 22, weight: .semibold, design: .monospaced))
                    .textSelection(.enabled)
                Text(
                    L10n.t(
                        "来源 \(result.provider) · \(result.fetchedAt.formatted(date: .omitted, time: .standard)) 更新",
                        "Source \(result.provider) · updated \(result.fetchedAt.formatted(date: .omitted, time: .standard))"
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.setString(result.address, forType: .string)
            } label: {
                Label(L10n.t("复制 IP", "Copy IP"), systemImage: "doc.on.doc")
            }
            .buttonStyle(.bordered)
        }
        .padding(16)
        .surfaceCard()
    }

    private var summary: some View {
        let active = model.interfaces.filter { $0.isUp && !$0.isLoopback }
        let ipv4 = active.filter { $0.family == "IPv4" }.count
        let ipv6 = active.filter { $0.family == "IPv6" }.count

        return HStack(spacing: 12) {
            MetricCard(
                title: L10n.t("活动接口", "Active Interfaces"),
                value: "\(Set(active.map(\.name)).count)",
                detail: L10n.t("排除回环接口", "Loopback excluded"),
                systemImage: "network",
                tint: .purple
            )
            MetricCard(
                title: L10n.t("IPv4 地址", "IPv4 Addresses"),
                value: "\(ipv4)",
                detail: L10n.t("已启用接口", "Up interfaces"),
                systemImage: "4.circle",
                tint: .blue
            )
            MetricCard(
                title: L10n.t("IPv6 地址", "IPv6 Addresses"),
                value: "\(ipv6)",
                detail: L10n.t("已启用接口", "Up interfaces"),
                systemImage: "6.circle",
                tint: .green
            )
        }
    }

    private var interfaceGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.adaptive(minimum: 290), spacing: 12)
            ],
            spacing: 12
        ) {
            ForEach(model.interfaces) { interface in
                HStack(alignment: .top, spacing: 13) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(
                                interface.isUp
                                    ? Color.accentColor.opacity(0.12)
                                    : Color.secondary.opacity(0.1)
                            )
                        Image(systemName: interface.isLoopback ? "arrow.triangle.2.circlepath" : "cable.connector")
                            .foregroundStyle(interface.isUp ? Color.accentColor : .secondary)
                    }
                    .frame(width: 38, height: 38)

                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(interface.name)
                                .font(.system(.callout, design: .monospaced).weight(.semibold))
                            Spacer()
                            Text(interface.family)
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background {
                                    Capsule()
                                        .fill(Color.accentColor.opacity(0.1))
                                }
                        }
                        Text(interface.address)
                            .font(.system(.callout, design: .monospaced))
                            .textSelection(.enabled)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                        HStack(spacing: 6) {
                            Circle()
                                .fill(interface.isUp ? Color.green : Color.secondary)
                                .frame(width: 7, height: 7)
                            Text(interface.isUp ? "UP" : "DOWN")
                            if interface.isLoopback {
                                Text(L10n.t("· 回环", "· Loopback"))
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(15)
                .surfaceCard()
            }
        }
    }
}

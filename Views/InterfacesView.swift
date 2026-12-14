import NetProbeCore
import SwiftUI

struct InterfacesView: View {
    let model: NetProbeModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let error = model.interfaceError {
                    ErrorBanner(message: error)
                }

                if model.isRunning, model.activeTool == .interfaces {
                    ProgressView("正在读取网络接口…")
                        .frame(maxWidth: .infinity, minHeight: 300)
                        .surfaceCard()
                } else if model.interfaces.isEmpty {
                    EmptyProbeView(
                        systemImage: "laptopcomputer",
                        title: "查看本机网络接口",
                        detail: "点击“开始探测”读取活动的 IPv4、IPv6 地址和链路状态。"
                    )
                    .frame(minHeight: 380)
                } else {
                    summary
                    interfaceGrid
                }
            }
            .padding(24)
        }
    }

    private var summary: some View {
        let active = model.interfaces.filter { $0.isUp && !$0.isLoopback }
        let ipv4 = active.filter { $0.family == "IPv4" }.count
        let ipv6 = active.filter { $0.family == "IPv6" }.count

        return HStack(spacing: 12) {
            MetricCard(
                title: "活动接口",
                value: "\(Set(active.map(\.name)).count)",
                detail: "排除回环接口",
                systemImage: "network",
                tint: .purple
            )
            MetricCard(
                title: "IPv4 地址",
                value: "\(ipv4)",
                detail: "已启用接口",
                systemImage: "4.circle",
                tint: .blue
            )
            MetricCard(
                title: "IPv6 地址",
                value: "\(ipv6)",
                detail: "已启用接口",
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
                                Text("· Loopback")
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

import MacNetworkToolCore
import SwiftUI

struct RouteView: View {
    let model: MacNetworkToolModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                targetHint

                if let error = model.routeError {
                    ErrorBanner(message: error)
                }
                if let error = model.interactionError {
                    ErrorBanner(message: error)
                }

                if let route = model.defaultRoute {
                    gatewayCard(route)
                }

                if model.isRunning, model.activeTool == .route {
                    VStack(spacing: 15) {
                        ProgressView()
                            .controlSize(.large)
                        Text("正在追踪到 \(model.targetHost) 的路由")
                            .font(.headline)
                        Text("逐跳等待响应，通常需要数秒")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 320)
                    .surfaceCard()
                } else if !model.routeHops.isEmpty {
                    hopList
                } else {
                    EmptyProbeView(
                        systemImage: "point.topleft.down.to.point.bottomright.curvepath",
                        title: "查看数据包经过的路径",
                        detail: "开始探测后，Mac Network Tool 会显示默认网关以及最多 20 跳的 Traceroute 结果。"
                    )
                    .frame(minHeight: 340)
                }
            }
            .padding(24)
        }
    }

    private var targetHint: some View {
        HStack {
            Label("Traceroute 目标", systemImage: "scope")
                .font(.callout.weight(.semibold))
            Text(model.targetHost)
                .font(.system(.callout, design: .monospaced))
                .foregroundStyle(.secondary)
            Spacer()
            Text("最多 20 跳 · 每跳 1 次探测")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .surfaceCard()
    }

    private func gatewayCard(_ route: DefaultRoute) -> some View {
        HStack(spacing: 12) {
            MetricCard(
                title: "默认网关",
                value: route.gateway,
                detail: "本机默认出口",
                systemImage: "door.left.hand.open",
                tint: .orange
            )
            MetricCard(
                title: "出口接口",
                value: route.interface,
                detail: "活动网络接口",
                systemImage: "cable.connector",
                tint: .blue
            )
            MetricCard(
                title: "路径 MTU",
                value: route.mtu.map(String.init) ?? "—",
                detail: "默认路由 MTU",
                systemImage: "ruler",
                tint: .purple
            )
        }
    }

    private var hopList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("路由路径")
                    .font(.headline)
                Spacer()
                Text("\(model.routeHops.count) 跳")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 14)

            ForEach(Array(model.routeHops.enumerated()), id: \.element.id) { index, hop in
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 0) {
                        Text("\(hop.number)")
                            .font(.system(.callout, design: .monospaced).weight(.semibold))
                            .frame(width: 34, height: 34)
                            .background {
                                Circle()
                                    .fill(
                                        hop.isTimeout
                                            ? Color.secondary.opacity(0.14)
                                            : Color.accentColor.opacity(0.14)
                                    )
                            }
                        if index < model.routeHops.count - 1 {
                            Rectangle()
                                .fill(Color.primary.opacity(0.1))
                                .frame(width: 2, height: 44)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        if hop.isTimeout {
                            Text("请求超时")
                                .font(.callout.weight(.medium))
                                .foregroundStyle(.secondary)
                            Text("路由器未返回 ICMP 超时报文")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        } else {
                            Text(hop.addresses.joined(separator: " · "))
                                .font(.system(.callout, design: .monospaced).weight(.medium))
                                .textSelection(.enabled)
                            if !hop.rtts.isEmpty {
                                Text(
                                    hop.rtts.map { String(format: "%.3f ms", $0) }
                                        .joined(separator: "  /  ")
                                )
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Spacer()
                }
                .padding(.bottom, index < model.routeHops.count - 1 ? 10 : 0)
            }
        }
        .padding(17)
        .surfaceCard()
    }
}

import AppKit
import NetProbeCore
import SwiftUI

struct PortsView: View {
    let model: NetProbeModel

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

                if model.isRunning, model.activeTool == .ports {
                    VStack(spacing: 15) {
                        ProgressView()
                            .controlSize(.large)
                        Text("正在探测 \(model.targetHost)")
                            .font(.headline)
                        Text("\(model.portTargetCount) 个 \(model.transport.rawValue) 端口 · 最大并发 32")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 300)
                    .surfaceCard()
                } else if !model.portResults.isEmpty {
                    resultSummary
                    resultList
                } else {
                    EmptyProbeView(
                        systemImage: "network",
                        title: "检查端口可达性",
                        detail: "输入端口或范围，然后开始探测。TCP 使用握手结果；UDP 会明确标注无法确认的静默响应。"
                    )
                    .frame(minHeight: 350)
                }
            }
            .padding(24)
        }
    }

    private var controls: some View {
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

            VStack(alignment: .leading, spacing: 3) {
                Text("端口或范围")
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
        .padding(14)
        .surfaceCard()
    }

    private var semanticsNote: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle")
                .foregroundStyle(.blue)
            Text(
                model.transport == .udp
                    ? "UDP 没有握手。超时只表示未收到响应，不能证明端口关闭；收到 ICMP 端口不可达才表示明确拒绝。"
                    : "TCP 握手成功表示端口正在监听；连接拒绝表示端口未开放；超时可能由防火墙过滤造成。"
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
        HStack(spacing: 12) {
            MetricCard(
                title: "探测目标",
                value: "\(model.portResults.count)",
                detail: "\(model.transport.rawValue) 端口",
                systemImage: "number",
                tint: .blue
            )
            MetricCard(
                title: "开放 / 响应",
                value: "\(count(matching: ["开放", "收到响应"]))",
                detail: "得到明确可达结果",
                systemImage: "checkmark.circle",
                tint: .green
            )
            MetricCard(
                title: "拒绝 / 不可达",
                value: "\(count(matching: ["已拒绝", "不可达", "端口不可达"]))",
                detail: "目标明确拒绝连接",
                systemImage: "xmark.circle",
                tint: .red
            )
            MetricCard(
                title: "超时 / 无响应",
                value: "\(count(matching: ["超时 / 过滤", "无响应 / 无法确认"]))",
                detail: "需要结合协议语义判断",
                systemImage: "clock.badge.questionmark",
                tint: .orange
            )
        }
    }

    private var resultList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("\(model.transport.rawValue) 探测结果")
                    .font(.headline)
                Spacer()
                Text(model.targetHost)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 10)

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
                            Text(serviceName(result.port))
                                .font(.caption)
                                .foregroundStyle(.secondary)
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
        .padding(16)
        .surfaceCard()
    }

    private func count(matching outcomes: Set<String>) -> Int {
        model.portResults.filter { outcomes.contains($0.outcome) }.count
    }

    private func icon(for outcome: String) -> String {
        if ["开放", "收到响应"].contains(outcome) {
            return "checkmark.circle.fill"
        }
        if ["已拒绝", "不可达", "端口不可达"].contains(outcome) {
            return "xmark.circle.fill"
        }
        return "clock.badge.questionmark"
    }

    private func color(for outcome: String) -> Color {
        if ["开放", "收到响应"].contains(outcome) {
            return .green
        }
        if ["已拒绝", "不可达", "端口不可达"].contains(outcome) {
            return .red
        }
        return .orange
    }

    private func serviceName(_ port: UInt16) -> String {
        switch port {
        case 22: "SSH"
        case 25: "SMTP"
        case 53: "DNS"
        case 80: "HTTP"
        case 110: "POP3"
        case 123: "NTP"
        case 143: "IMAP"
        case 443: "HTTPS"
        case 445: "SMB"
        case 3389: "RDP"
        case 5432: "PostgreSQL"
        case 6379: "Redis"
        case 8080: "HTTP Alt"
        default: ""
        }
    }
}

import Charts
import NetProbeCore
import SwiftUI

struct PingView: View {
    let model: NetProbeModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                controls

                if let error = model.pingError {
                    ErrorBanner(message: error)
                }
                if let error = model.interactionError {
                    ErrorBanner(message: error)
                }

                if let result = model.pingResult {
                    summary(result)
                    if !result.samples.isEmpty {
                        latencyChart(result.samples)
                        packetList(result.samples)
                    }
                } else if model.isRunning, model.activeTool == .ping {
                    EmptyProbeView(
                        systemImage: "dot.radiowaves.left.and.right",
                        title: "正在等待 ICMP 响应",
                        detail: "目标为 \(model.targetHost)，完成后会显示延迟曲线和逐包结果。"
                    )
                    .frame(minHeight: 420)
                } else {
                    EmptyProbeView(
                        systemImage: "waveform.path.ecg",
                        title: "测量链路延迟",
                        detail: "输入域名或 IP，然后开始 Ping。结果会包含平均延迟、丢包率、抖动和逐包 TTL。"
                    )
                    .frame(minHeight: 420)
                }
            }
            .padding(24)
        }
    }

    private var controls: some View {
        HStack(spacing: 18) {
            Label("ICMP Echo", systemImage: "waveform.path.ecg")
                .font(.callout.weight(.semibold))
            Divider().frame(height: 18)
            Stepper(
                "次数 \(model.pingCount)",
                value: Binding(
                    get: { model.pingCount },
                    set: { model.pingCount = $0 }
                ),
                in: 1...10
            )
            .frame(width: 120)
            Divider().frame(height: 18)
            Label("间隔 1 秒", systemImage: "timer")
                .foregroundStyle(.secondary)
            Spacer()
            Text("IPv4 / IPv6")
                .font(.caption.monospaced())
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .surfaceCard()
    }

    private func summary(_ result: PingResult) -> some View {
        let summary = result.summary
        let average = summary?.average
        let loss = summary?.lossPercent ?? 100

        return HStack(spacing: 12) {
            MetricCard(
                title: "平均延迟",
                value: average.map { String(format: "%.2f ms", $0) } ?? "—",
                detail: "\(summary?.received ?? 0) / \(summary?.transmitted ?? 0) 个响应",
                systemImage: "speedometer",
                tint: .green
            )
            MetricCard(
                title: "丢包率",
                value: String(format: "%.1f%%", loss),
                detail: loss == 0 ? "全部数据包已返回" : "存在未响应的数据包",
                systemImage: "arrow.down.right.and.arrow.up.left",
                tint: loss == 0 ? .green : .orange
            )
            MetricCard(
                title: "延迟范围",
                value: rangeText(summary),
                detail: "最小值 → 最大值",
                systemImage: "arrow.left.and.right",
                tint: .blue
            )
            MetricCard(
                title: "抖动",
                value: summary?.standardDeviation.map {
                    String(format: "%.2f ms", $0)
                } ?? "—",
                detail: "标准差",
                systemImage: "alternatingcurrent",
                tint: .purple
            )
        }
    }

    private func latencyChart(_ samples: [PingSample]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("延迟曲线")
                    .font(.headline)
                Spacer()
                Text("毫秒 / 数据包序号")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Chart {
                ForEach(samples) { sample in
                    AreaMark(
                        x: .value("序号", sample.sequence),
                        y: .value("延迟", sample.milliseconds)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color.accentColor.opacity(0.24),
                                Color.accentColor.opacity(0.02)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value("序号", sample.sequence),
                        y: .value("延迟", sample.milliseconds)
                    )
                    .foregroundStyle(Color.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("序号", sample.sequence),
                        y: .value("延迟", sample.milliseconds)
                    )
                    .symbolSize(42)
                    .foregroundStyle(Color.accentColor)
                }
            }
            .chartYScale(domain: 0...chartUpperBound(samples))
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: min(8, max(2, samples.count))))
            }
            .frame(height: 190)
        }
        .padding(16)
        .surfaceCard()
    }

    private func packetList(_ samples: [PingSample]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("逐包结果")
                    .font(.headline)
                Spacer()
                Text("\(samples.count) 个样本")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 10)

            ForEach(Array(samples.enumerated()), id: \.element.id) { index, sample in
                if index > 0 {
                    Divider()
                }
                HStack(spacing: 14) {
                    Text("#\(sample.sequence)")
                        .font(.system(.callout, design: .monospaced).weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 42, alignment: .leading)
                    Text("\(sample.bytes) bytes")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .frame(width: 72, alignment: .leading)
                    Text("TTL \(sample.ttl)")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(String(format: "%.3f ms", sample.milliseconds))
                        .font(.system(.callout, design: .monospaced).weight(.semibold))
                }
                .padding(.vertical, 10)
            }
        }
        .padding(16)
        .surfaceCard()
    }

    private func rangeText(_ summary: PingSummary?) -> String {
        guard
            let minimum = summary?.minimum,
            let maximum = summary?.maximum
        else {
            return "—"
        }
        return String(format: "%.1f–%.1f ms", minimum, maximum)
    }

    private func chartUpperBound(_ samples: [PingSample]) -> Double {
        let maximum = samples.map(\.milliseconds).max() ?? 1
        return max(1, maximum * 1.35)
    }
}

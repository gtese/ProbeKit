import Charts
import MacNetworkToolCore
import SwiftUI

struct PingView: View {
    let model: MacNetworkToolModel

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

                if !model.pingRuns.isEmpty {
                    targetOverview
                    if let run = selectedRun {
                        targetDetail(run)
                    }
                } else if model.isRunning, model.activeTool == .ping {
                    EmptyProbeView(
                        systemImage: "dot.radiowaves.left.and.right",
                        title: "正在准备 Ping",
                        detail: "每个目标都会独立显示实时进度、延迟和丢包情况。"
                    )
                    .frame(minHeight: 380)
                } else {
                    EmptyProbeView(
                        systemImage: "waveform.path.ecg",
                        title: "批量实时 Ping",
                        detail: "每行输入一个域名或 IP，也可以使用逗号分隔。默认无限发送直到手动停止，也可开启限制次数。"
                    )
                    .frame(minHeight: 380)
                }
            }
            .padding(24)
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 18) {
                Label("ICMP Echo", systemImage: "waveform.path.ecg")
                    .font(.callout.weight(.semibold))
                Divider().frame(height: 18)
                Toggle(
                    L10n.t("限制次数", "Limit packets"),
                    isOn: Binding(
                        get: { model.pingLimitEnabled },
                        set: { model.pingLimitEnabled = $0 }
                    )
                )
                .toggleStyle(.switch)
                .controlSize(.small)
                if model.pingLimitEnabled {
                    Stepper(
                        L10n.t("次数 \(model.pingCount)", "Count \(model.pingCount)"),
                        value: Binding(
                            get: { model.pingCount },
                            set: { model.pingCount = $0 }
                        ),
                        in: 1...1_000
                    )
                    .frame(width: 142)
                } else {
                    Label("无限运行，直到手动停止", systemImage: "infinity")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.blue)
                }
                Divider().frame(height: 18)
                Label("间隔 1 秒", systemImage: "timer")
                    .foregroundStyle(.secondary)
                Spacer()
                Text("最多 \(PingTargetParser.maximumTargets) 个地址")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("目标地址（每行一个）")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("支持换行、逗号或分号")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                ZStack(alignment: .topLeading) {
                    if model.pingTargetsInput.isEmpty {
                        Text("例如：\n1.1.1.1\nexample.com")
                            .font(.system(.body, design: .monospaced))
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 8)
                            .allowsHitTesting(false)
                    }
                    TextEditor(
                        text: Binding(
                        get: { model.pingTargetsInput },
                        set: { model.pingTargetsInput = $0 }
                        )
                    )
                    .font(.system(.body, design: .monospaced))
                    .scrollContentBackground(.hidden)
                    .frame(height: 74)
                }
            }
            .padding(8)
            .background {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.1))
            }

            Text("重复地址会自动去除，多个目标并行测速；默认无限发送，完整记录每个包的响应或超时。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .surfaceCard()
    }

    private var selectedRun: PingTargetState? {
        if let selected = model.selectedPingTarget,
           let run = model.pingRuns.first(where: { $0.host == selected }) {
            return run
        }
        return model.pingRuns.first
    }

    private var completedTargetCount: Int {
        model.pingRuns.filter {
            $0.status == .completed
                || $0.status == .failed
                || $0.status == .cancelled
        }.count
    }

    private var targetOverview: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("目标概览")
                    .font(.headline)
                Spacer()
                Text("\(completedTargetCount) / \(model.pingRuns.count) 已结束")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 235), spacing: 12)],
                spacing: 12
            ) {
                ForEach(model.pingRuns) { run in
                    Button {
                        model.selectedPingTarget = run.host
                    } label: {
                        targetRunCard(run)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func targetRunCard(_ run: PingTargetState) -> some View {
        let summary = run.result.summary
        let selected = selectedRun?.host == run.host

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: statusIcon(run.status))
                    .foregroundStyle(statusColor(run.status))
                Text(run.host)
                    .font(.system(.callout, design: .monospaced).weight(.semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Text(statusTitle(run.status))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(statusColor(run.status))
            }

            if let targetCount = run.targetCount {
                ProgressView(
                    value: min(Double(run.progress) / Double(max(targetCount, 1)), 1)
                )
                .progressViewStyle(.linear)
                .tint(statusColor(run.status))
            } else if run.status == .running || run.status == .queued {
                ProgressView()
                    .progressViewStyle(.linear)
                    .tint(statusColor(run.status))
            }

            HStack(spacing: 12) {
                Text(
                    run.targetCount.map { "\(run.progress) / \($0)" }
                        ?? "\(run.progress) 包 · \(run.status == .cancelled ? "已停止" : "无限")"
                )
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                if let average = summary?.average {
                    Text(String(format: "%.2f ms", average))
                        .font(.caption.monospacedDigit().weight(.semibold))
                }
                if let loss = summary?.lossPercent {
                    Text(String(format: "丢包 %.1f%%", loss))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(loss > 0 ? .orange : .secondary)
                }
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard()
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(
                    selected ? Color.accentColor.opacity(0.8) : Color.clear,
                    lineWidth: 2
                )
        }
    }

    private func targetDetail(_ run: PingTargetState) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(run.host)
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                    Text("实时 Ping · 每个地址独立并行")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(statusTitle(run.status))
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(statusColor(run.status))
                Text(
                    run.targetCount.map { "\(run.progress) / \($0)" }
                        ?? "\(run.progress) 包 · 无限"
                )
                    .font(.system(.callout, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            if let error = run.errorMessage {
                ErrorBanner(message: error)
            }

            summary(run.result)

            if !run.samples.isEmpty {
                latencyChart(run.samples)
            } else if run.status == .running || run.status == .queued {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在等待首个 ICMP 响应…")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(14)
                .surfaceCard()
            }

            let rows = packetRows(run)
            if !rows.isEmpty {
                packetList(run, rows: rows)
            }
        }
    }

    private func summary(_ result: PingResult) -> some View {
        let summary = result.summary
        let average = summary?.average
        let loss = summary?.lossPercent ?? 0

        return HStack(spacing: 12) {
            MetricCard(
                title: "平均延迟",
                value: average.map { String(format: "%.2f ms", $0) } ?? "—",
                detail: "\(summary?.received ?? result.samples.count) / \(summary?.transmitted ?? 0) 个响应",
                systemImage: "speedometer",
                tint: .green
            )
            MetricCard(
                title: "丢包率",
                value: String(format: "%.1f%%", loss),
                detail: (summary?.transmitted ?? 0) == 0
                    ? "等待首个数据包"
                    : (loss == 0 ? "已发送数据包均已返回" : "存在未响应的数据包"),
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
                Text("\(samples.count) 个响应 · 毫秒 / 序号")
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
                    .interpolationMethod(.monotone)

                    LineMark(
                        x: .value("序号", sample.sequence),
                        y: .value("延迟", sample.milliseconds)
                    )
                    .foregroundStyle(Color.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .interpolationMethod(.monotone)

                    PointMark(
                        x: .value("序号", sample.sequence),
                        y: .value("延迟", sample.milliseconds)
                    )
                    .symbolSize(samples.count > 60 ? 18 : 42)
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

    private func packetList(
        _ run: PingTargetState,
        rows: [PingPacketRow]
    ) -> some View {
        let isLive = run.status == .running
        let visibleRows = isLive ? Array(rows.suffix(12)) : rows

        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(isLive ? "最近逐包结果" : "逐包结果")
                    .font(.headline)
                Spacer()
                Text(
                    isLive
                        ? "显示最近 \(visibleRows.count) 个 / 已发送 \(run.progress)"
                        : "\(rows.count) 个数据包"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.bottom, 10)

            LazyVStack(spacing: 0) {
                ForEach(Array(visibleRows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 {
                        Divider()
                    }
                    if let sample = row.sample {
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
                    } else {
                        HStack(spacing: 14) {
                            Text("#\(row.sequence)")
                                .font(.system(.callout, design: .monospaced).weight(.semibold))
                                .foregroundStyle(.secondary)
                                .frame(width: 42, alignment: .leading)
                            Text("请求超时")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.orange)
                            Spacer()
                            Text("无响应")
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(.orange)
                        }
                        .padding(.vertical, 10)
                    }
                }
            }
        }
        .padding(16)
        .surfaceCard()
    }

    private func packetRows(_ run: PingTargetState) -> [PingPacketRow] {
        let samplesBySequence = Dictionary(
            uniqueKeysWithValues: run.samples.map { ($0.sequence, $0) }
        )
        let sequences = Set(run.samples.map(\.sequence))
            .union(run.timedOutSequences)
            .sorted()
        return sequences.map {
            PingPacketRow(sequence: $0, sample: samplesBySequence[$0])
        }
    }

    private func statusTitle(_ status: PingTargetStatus) -> String {
        switch status {
        case .queued: "等待中"
        case .running: "进行中"
        case .completed: "已完成"
        case .failed: "失败"
        case .cancelled: "已取消"
        }
    }

    private func statusIcon(_ status: PingTargetStatus) -> String {
        switch status {
        case .queued: "clock"
        case .running: "dot.radiowaves.left.and.right"
        case .completed: "checkmark.circle.fill"
        case .failed: "xmark.octagon.fill"
        case .cancelled: "stop.circle.fill"
        }
    }

    private func statusColor(_ status: PingTargetStatus) -> Color {
        switch status {
        case .queued: .secondary
        case .running: .accentColor
        case .completed: .green
        case .failed: .red
        case .cancelled: .orange
        }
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

private struct PingPacketRow: Identifiable {
    let sequence: Int
    let sample: PingSample?

    var id: Int { sequence }
}

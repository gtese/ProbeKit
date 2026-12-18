import MacNetworkToolCore
import SwiftUI

struct SubnetScanView: View {
    let model: MacNetworkToolModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                controls

                if let error = model.subnetError {
                    ErrorBanner(message: error)
                }
                if let error = model.interactionError {
                    ErrorBanner(message: error)
                }

                if !model.subnetTargets.isEmpty {
                    progressCard
                    summary
                    legend
                    resultGrid
                } else {
                    EmptyProbeView(
                        systemImage: "square.grid.3x3.fill",
                        title: "扫描 IPv4 网段",
                        detail: "输入 CIDR 网段或地址范围，检测主机是否存活，或扫描这些主机上的指定端口。检测到显示绿色，未检测到显示灰色。"
                    )
                    .frame(minHeight: 380)
                }
            }
            .padding(24)
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Label("网段扫描", systemImage: "square.grid.3x3.fill")
                    .font(.callout.weight(.semibold))
                Spacer()
                Picker(
                    "扫描模式",
                    selection: Binding(
                        get: { model.subnetMode },
                        set: { model.subnetMode = $0 }
                    )
                ) {
                    ForEach(SubnetScanMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 230)
            }

            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("IPv4 网段 / 地址范围")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField(
                        "192.168.1.0/24 或 192.168.1.1-192.168.1.254",
                        text: Binding(
                            get: { model.subnetInput },
                            set: { model.subnetInput = $0 }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .onSubmit {
                        model.startSelected()
                    }
                }

                if model.subnetMode == .ports {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("TCP 端口（最多 \(SubnetTargetParser.maximumPorts) 个）")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        TextField(
                            "22,80,443,8000-8010",
                            text: Binding(
                                get: { model.subnetPortSpec },
                                set: { model.subnetPortSpec = $0 }
                            )
                        )
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .frame(width: 220)
                        .onSubmit {
                            model.startSelected()
                        }
                    }
                }
            }

            HStack(alignment: .top, spacing: 9) {
                Image(systemName: model.subnetMode == .alive ? "waveform.path.ecg" : "network")
                    .foregroundStyle(.cyan)
                Text(modeExplanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("单次最多 \(SubnetTargetParser.maximumHosts) 个地址")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(15)
        .surfaceCard()
    }

    private var modeExplanation: String {
        switch model.subnetMode {
        case .alive:
            "使用 ICMP Echo 判断主机是否存活。收到响应显示绿色，超时或无响应显示灰色。"
        case .ports:
            "对每个地址尝试指定 TCP 端口握手。至少一个端口开放显示绿色，未检测到开放端口显示灰色。"
        }
    }

    private var displayedMode: SubnetScanMode {
        model.lastSubnetMode ?? model.subnetMode
    }

    private var detectedCount: Int {
        model.subnetTargets.filter { $0.status == .detected }.count
    }

    private var notDetectedCount: Int {
        model.subnetTargets.filter { $0.status == .notDetected }.count
    }

    private var progressCard: some View {
        let total = max(model.subnetTargetCount, 1)
        let fraction = min(Double(model.subnetProgress) / Double(total), 1)
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                if model.isRunning, model.activeTool == .subnet {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
                Text(
                    model.isRunning && model.activeTool == .subnet
                        ? "正在扫描 \(displayedMode.title)"
                        : "扫描完成 · \(displayedMode.title)"
                )
                .font(.headline)
                Spacer()
                Text("\(model.subnetProgress) / \(model.subnetTargetCount)")
                    .font(.system(.callout, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            ProgressView(value: fraction)
                .progressViewStyle(.linear)
                .tint(.cyan)
        }
        .padding(15)
        .surfaceCard()
    }

    private var summary: some View {
        HStack(spacing: 12) {
            MetricCard(
                title: "扫描地址",
                value: "\(model.subnetTargetCount)",
                detail: displayedMode.title,
                systemImage: "number",
                tint: .cyan
            )
            MetricCard(
                title: displayedMode == .alive ? "存活" : "存在开放端口",
                value: "\(detectedCount)",
                detail: "检测到 · 绿色",
                systemImage: "checkmark.circle.fill",
                tint: .green
            )
            MetricCard(
                title: "未检测到",
                value: "\(notDetectedCount)",
                detail: "无符合结果 · 灰色",
                systemImage: "minus.circle.fill",
                tint: .gray
            )
            MetricCard(
                title: "待完成",
                value: "\(max(model.subnetTargetCount - model.subnetProgress, 0))",
                detail: model.isRunning ? "实时更新中" : "扫描已结束",
                systemImage: "hourglass",
                tint: .orange
            )
        }
    }

    private var legend: some View {
        HStack(spacing: 18) {
            Label("检测到", systemImage: "circle.fill")
                .foregroundStyle(.green)
            Label("未检测到", systemImage: "circle.fill")
                .foregroundStyle(.gray)
            Label("等待 / 已取消", systemImage: "circle")
                .foregroundStyle(.secondary)
            Spacer()
            if displayedMode == .ports, !model.lastSubnetPorts.isEmpty {
                Text("TCP " + model.lastSubnetPorts.map(String.init).joined(separator: ", "))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 4)
    }

    private var resultGrid: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 155, maximum: 230), spacing: 10)],
            spacing: 10
        ) {
            ForEach(model.subnetTargets) { target in
                targetCard(target)
            }
        }
    }

    private func targetCard(_ target: SubnetTargetState) -> some View {
        let detected = target.status == .detected
        let tint: Color = detected ? .green : .gray
        let fillOpacity = detected ? 0.11 : 0.07

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                Image(systemName: statusIcon(target.status))
                    .foregroundStyle(statusColor(target.status))
                Text(target.address)
                    .font(.system(.callout, design: .monospaced).weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                Spacer()
            }

            Text(statusTitle(target))
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
                .lineLimit(2)

            if displayedMode == .alive,
               let detail = target.detail,
               !detail.isEmpty {
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            if let latency = target.latencyMilliseconds {
                Text(String(format: "%.2f ms", latency))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 100, alignment: .topLeading)
        .background {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(tint.opacity(fillOpacity))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(
                    tint.opacity(detected ? 0.5 : 0.22),
                    lineWidth: detected ? 1.5 : 1
                )
        }
    }

    private func statusIcon(_ status: SubnetTargetStatus) -> String {
        switch status {
        case .detected: "checkmark.circle.fill"
        case .notDetected: "minus.circle.fill"
        case .pending, .scanning: "circle.dotted"
        case .cancelled: "circle"
        }
    }

    private func statusColor(_ status: SubnetTargetStatus) -> Color {
        switch status {
        case .detected: .green
        case .notDetected, .pending, .scanning, .cancelled: .gray
        }
    }

    private func statusTitle(_ target: SubnetTargetState) -> String {
        switch target.status {
        case .detected:
            if displayedMode == .alive {
                return "存活"
            }
            return "开放端口 " + target.openPorts.map(String.init).joined(separator: ", ")
        case .notDetected:
            return displayedMode == .alive ? "未检测到" : "未检测到开放端口"
        case .pending, .scanning:
            return "等待检测"
        case .cancelled:
            return "已取消"
        }
    }
}

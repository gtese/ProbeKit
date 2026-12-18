import MacNetworkToolCore
import SwiftUI

struct BandwidthView: View {
    let model: MacNetworkToolModel

    private let durations: [Double] = [5, 10, 30]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                controls

                if let error = model.bandwidthError {
                    ErrorBanner(message: error)
                }
                if let error = model.interactionError {
                    ErrorBanner(message: error)
                }

                if model.isRunning, model.activeTool == .bandwidth {
                    liveCard
                } else if model.bandwidthTotalBytes > 0 || !model.bandwidthResults.isEmpty || model.bandwidthListeningPort != nil {
                    summaryCard
                    if !model.bandwidthResults.isEmpty {
                        resultList
                    }
                } else {
                    EmptyProbeView(
                        systemImage: "arrow.up.arrow.down.circle.fill",
                        title: L10n.t("iperf 风格 TCP 带宽测试", "iperf-style TCP bandwidth test"),
                        detail: L10n.t(
                            "一台设备选择“服务端”并启动监听，另一台选择“客户端”连接该 IP 和端口，即可测试上传或下载吞吐。支持多并发 TCP 流。",
                            "Start this app in Server mode on one device, then connect in Client mode from another device using its IP and port to measure upload or download throughput with parallel TCP streams."
                        )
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
                Label(L10n.t("运行角色", "Role"), systemImage: "person.2.fill")
                    .font(.callout.weight(.semibold))
                Spacer()
                Picker(
                    "Bandwidth mode",
                    selection: Binding(
                        get: { model.bandwidthMode },
                        set: { model.bandwidthMode = $0 }
                    )
                ) {
                    ForEach(BandwidthMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 210)
                .disabled(model.isRunning)
            }

            HStack(alignment: .bottom, spacing: 14) {
                if model.bandwidthMode == .client {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.t("方向", "Direction"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Picker(
                            "Direction",
                            selection: Binding(
                                get: { model.bandwidthDirection },
                                set: { model.bandwidthDirection = $0 }
                            )
                        ) {
                            ForEach(BandwidthDirection.allCases) { direction in
                                Text(direction.title).tag(direction)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 170)
                        .disabled(model.isRunning)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.t("端口", "Port"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    TextField(
                        "5201",
                        text: Binding(
                            get: { String(model.bandwidthPort) },
                            set: { model.bandwidthPort = Int($0) ?? 0 }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                    .font(.system(.body, design: .monospaced))
                    .frame(width: 90)
                    .disabled(model.isRunning)
                }

                if model.bandwidthMode == .client {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.t("测试时长", "Duration"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Picker(
                            "Duration",
                            selection: Binding(
                                get: { model.bandwidthDuration },
                                set: { model.bandwidthDuration = $0 }
                            )
                        ) {
                            ForEach(durations, id: \.self) { duration in
                                Text("\(Int(duration))s").tag(duration)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 180)
                        .disabled(model.isRunning)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.t("并发流", "Streams"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Stepper(
                        "\(model.bandwidthStreams)",
                        value: Binding(
                            get: { model.bandwidthStreams },
                            set: { model.bandwidthStreams = $0 }
                        ),
                        in: 1...8
                    )
                    .frame(width: 96)
                    .disabled(model.isRunning)
                }
                Spacer()
            }

            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "info.circle")
                    .foregroundStyle(.blue)
                Text(explanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding(15)
        .surfaceCard()
    }

    private var explanation: String {
        if model.bandwidthMode == .server {
            return L10n.t(
                "服务端监听本机所有 IPv4 接口，端口默认 5201；客户端可上传或下载数据。持续运行直到手动取消。请在可信局域网使用。",
                "The server listens on all local IPv4 interfaces, default port 5201. Clients can upload or download data. Runs until cancelled. Use on a trusted network."
            )
        }
        return L10n.t(
            "客户端连接右上角主机。上传会持续发送数据；下载持续接收数据。结果单位为 Mbps（1 Mbps = 1,000,000 bit/s）。",
            "The client connects to the host in the upper-right field. Upload sends data; download receives it. Results use Mbps (1 Mbps = 1,000,000 bit/s)."
        )
    }

    private var liveCard: some View {
        VStack(spacing: 15) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(
                        model.bandwidthMode == .server
                            ? L10n.t("服务端正在监听", "Server Listening")
                            : L10n.t("正在测试带宽", "Measuring Bandwidth")
                    )
                    .font(.headline)
                    if let port = model.bandwidthListeningPort {
                        Text(L10n.t("端口 \(port) · 所有 IPv4 接口", "Port \(port) · all IPv4 interfaces"))
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                ProgressView()
                    .controlSize(.small)
                Text(L10n.t("活动流 \(model.bandwidthActiveStreamCount)", "Active streams \(model.bandwidthActiveStreamCount)"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(String(format: "%.2f Mbps", model.bandwidthInstantMbps))
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.blue)

            if model.bandwidthMode == .client {
                ProgressView()
                    .progressViewStyle(.linear)
                    .tint(.blue)
            }

            HStack(spacing: 12) {
                liveMetric(
                    L10n.t("累计传输", "Transferred"),
                    formatBytes(model.bandwidthTotalBytes)
                )
                liveMetric(
                    L10n.t("角色", "Role"),
                    model.bandwidthMode.title
                )
                if model.bandwidthMode == .client {
                    liveMetric(L10n.t("方向", "Direction"), model.bandwidthDirection.title)
                }
                liveMetric(L10n.t("并发流", "Streams"), "\(model.bandwidthStreams)")
            }
        }
        .padding(20)
        .surfaceCard()
    }

    private func liveMetric(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.callout, design: .rounded).weight(.semibold))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }

    private var summaryCard: some View {
        HStack(spacing: 12) {
            MetricCard(
                title: L10n.t("最近速率", "Last Rate"),
                value: String(format: "%.2f Mbps", bestRate),
                detail: lastResultSummary,
                systemImage: "speedometer",
                tint: .blue
            )
            MetricCard(
                title: L10n.t("累计传输", "Transferred"),
                value: formatBytes(totalBytes),
                detail: L10n.t("本次运行合计", "Total for this run"),
                systemImage: "arrow.up.arrow.down",
                tint: .green
            )
            MetricCard(
                title: L10n.t("端口", "Port"),
                value: "\(model.bandwidthListeningPort ?? UInt16(clamping: model.bandwidthPort))",
                detail: model.bandwidthMode == .client
                    ? model.targetHost
                    : L10n.t("服务端监听端口", "Server listening port"),
                systemImage: "number",
                tint: .indigo
            )
            MetricCard(
                title: L10n.t("结果数", "Results"),
                value: "\(model.bandwidthResults.count)",
                detail: model.bandwidthMode == .server
                    ? L10n.t("每个流完成一条", "One per completed stream")
                    : L10n.t("客户端汇总", "Client aggregate"),
                systemImage: "list.number",
                tint: .orange
            )
        }
    }

    private var bestRate: Double {
        model.bandwidthResults.first?.megabitsPerSecond ?? model.bandwidthInstantMbps
    }

    private var totalBytes: Int64 {
        model.bandwidthTotalBytes
    }

    private var lastResultSummary: String {
        guard let result = model.bandwidthResults.first else {
            return L10n.t("等待测量", "Waiting for measurement")
        }
        return "\(result.direction.title) · \(String(format: "%.1fs", result.durationSeconds))"
    }

    private var resultList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(L10n.t("测试结果", "Test Results"))
                    .font(.headline)
                Spacer()
                Text(L10n.t("Mbps = 百万比特每秒", "Mbps = megabits per second"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 9)

            ForEach(Array(model.bandwidthResults.enumerated()), id: \.element.id) { index, result in
                if index > 0 {
                    Divider()
                }
                HStack(spacing: 12) {
                    Image(systemName: result.direction == .upload ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                        .foregroundStyle(result.direction == .upload ? Color.blue : Color.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(result.direction.title)
                            .font(.callout.weight(.semibold))
                        Text("\(result.mode.title) · \(result.streams) " + L10n.t("流", "streams"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(formatBytes(result.totalBytes))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text(String(format: "%.1fs", result.durationSeconds))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Text(String(format: "%.2f Mbps", result.megabitsPerSecond))
                        .font(.system(.callout, design: .monospaced).weight(.semibold))
                        .foregroundStyle(.blue)
                        .frame(width: 130, alignment: .trailing)
                }
                .padding(.vertical, 10)
            }
        }
        .padding(16)
        .surfaceCard()
    }

    private func formatBytes(_ bytes: Int64) -> String {
        let value = Double(bytes)
        if value >= 1_000_000_000 {
            return String(format: "%.2f GB", value / 1_000_000_000)
        }
        if value >= 1_000_000 {
            return String(format: "%.2f MB", value / 1_000_000)
        }
        if value >= 1_000 {
            return String(format: "%.2f KB", value / 1_000)
        }
        return "\(bytes) B"
    }
}

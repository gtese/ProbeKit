import AppKit
import MacNetworkToolCore
import SwiftUI

struct WhoisView: View {
    let model: MacNetworkToolModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                controls
                semanticsNote

                if let error = model.whoisError {
                    ErrorBanner(message: error)
                }
                if let error = model.interactionError {
                    ErrorBanner(message: error)
                }

                if let record = model.whoisRecord {
                    resultHeader(record)
                    highlights(record)
                    keyDetails(record)
                    if !record.nameServers.isEmpty {
                        nameServers(record.nameServers)
                    }
                    if !record.statuses.isEmpty {
                        statuses(record.statuses)
                    }
                    rawResponse(record.rawText)
                } else if model.isRunning, model.activeTool == .whois {
                    VStack(spacing: 14) {
                        ProgressView()
                            .controlSize(.large)
                        Text("正在查询 \(model.targetHost)")
                            .font(.headline)
                        Text("默认会跟随注册局引用；自定义服务器只查询一次。")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 340)
                    .surfaceCard()
                } else {
                    EmptyProbeView(
                        systemImage: "doc.text.magnifyingglass",
                        title: "查询域名、IP 或 ASN",
                        detail: "在右上角输入例如 example.com、1.1.1.1、2606:4700:4700::1111 或 AS13335，然后开始查询。"
                    )
                    .frame(minHeight: 380)
                }
            }
            .padding(24)
        }
    }

    private var controls: some View {
        HStack(alignment: .bottom, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Label("WHOIS 查询", systemImage: "doc.text.magnifyingglass")
                    .font(.callout.weight(.semibold))
                Text("支持域名、IPv4、IPv6 和 ASN；默认自动跟随注册局引用。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .leading, spacing: 4) {
                Text("自定义 WHOIS 服务器（可选）")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                TextField(
                    "例如 whois.verisign-grs.com",
                    text: Binding(
                        get: { model.whoisServer },
                        set: { model.whoisServer = $0 }
                    )
                )
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
                .frame(width: 270)
                .onSubmit {
                    model.startSelected()
                }
            }
        }
        .padding(15)
        .surfaceCard()
    }

    private var semanticsNote: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle")
                .foregroundStyle(.blue)
            Text("WHOIS 数据由各注册局和区域互联网注册机构提供，可能因隐私政策被隐藏，也可能存在缓存延迟。原始响应供核对。")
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

    private func resultHeader(_ record: WhoisRecord) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.indigo.opacity(0.12))
                Image(systemName: kindIcon(record.kind))
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.indigo)
            }
            .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(record.query)
                        .font(.system(size: 21, weight: .semibold, design: .rounded))
                        .textSelection(.enabled)
                    Text(record.kind.title)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.indigo.opacity(0.1), in: Capsule())
                        .foregroundStyle(.indigo)
                }
                HStack(spacing: 12) {
                    if let server = record.queriedServer {
                        Label(server, systemImage: "server.rack")
                    } else {
                        Label("自动选择注册局", systemImage: "arrow.triangle.branch")
                    }
                    Text(record.fetchedAt.formatted(date: .abbreviated, time: .standard))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                copyToPasteboard(record.rawText)
            } label: {
                Label("复制原始结果", systemImage: "doc.on.doc")
            }
            .buttonStyle(.bordered)
        }
        .padding(16)
        .surfaceCard()
    }

    private func highlights(_ record: WhoisRecord) -> some View {
        HStack(spacing: 12) {
            WhoisHighlightCard(
                title: record.registrar == nil ? "机构 / 组织" : "注册商",
                value: record.registrar ?? record.organization ?? "未提供",
                detail: record.organization ?? record.networkName ?? record.source ?? "注册信息",
                systemImage: "building.2",
                tint: .indigo
            )
            WhoisHighlightCard(
                title: record.networkRange == nil ? "ASN" : "网络范围",
                value: record.networkRange ?? record.asn ?? "—",
                detail: record.networkName ?? record.asn ?? "网络归属",
                systemImage: "network",
                tint: .blue
            )
            WhoisHighlightCard(
                title: "国家 / 地区",
                value: record.country ?? "—",
                detail: record.source.map { "数据源 \($0)" } ?? "注册机构",
                systemImage: "globe",
                tint: .teal
            )
            WhoisHighlightCard(
                title: "Abuse 联系",
                value: record.abuseEmail ?? "未提供",
                detail: "滥用或安全事件反馈",
                systemImage: "exclamationmark.shield",
                tint: record.abuseEmail == nil ? .secondary : .orange
            )
        }
    }

    private func keyDetails(_ record: WhoisRecord) -> some View {
        let rows = detailRows(record)
        return VStack(alignment: .leading, spacing: 0) {
            Text("关键信息")
                .font(.headline)
                .padding(.bottom, 10)
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    Divider()
                }
                HStack(alignment: .top, spacing: 14) {
                    Text(row.label)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 108, alignment: .leading)
                    Text(row.value)
                        .font(.callout)
                        .textSelection(.enabled)
                    Spacer()
                }
                .padding(.vertical, 9)
            }
        }
        .padding(16)
        .surfaceCard()
    }

    private func nameServers(_ servers: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("域名服务器")
                .font(.headline)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 220), spacing: 8)],
                alignment: .leading,
                spacing: 8
            ) {
                ForEach(servers, id: \.self) { server in
                    Label(server, systemImage: "server.rack")
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 7))
                }
            }
        }
        .padding(16)
        .surfaceCard()
    }

    private func statuses(_ statuses: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("状态")
                .font(.headline)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 160), spacing: 8)],
                alignment: .leading,
                spacing: 8
            ) {
                ForEach(statuses, id: \.self) { status in
                    Text(status)
                        .font(.caption.monospaced())
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.accentColor.opacity(0.08), in: Capsule())
                        .textSelection(.enabled)
                }
            }
        }
        .padding(16)
        .surfaceCard()
    }

    private func rawResponse(_ raw: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("原始 WHOIS 响应")
                    .font(.headline)
                Spacer()
                Text("\(raw.count) 字符")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Button {
                    copyToPasteboard(raw)
                } label: {
                    Label("复制", systemImage: "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .font(.caption)
            }
            Text(raw)
                .font(.system(size: 11, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color(nsColor: .textBackgroundColor).opacity(0.72))
                }
        }
        .padding(16)
        .surfaceCard()
    }

    private func detailRows(
        _ record: WhoisRecord
    ) -> [(label: String, value: String)] {
        var rows: [(String, String)] = []
        func append(_ label: String, _ value: String?) {
            guard let value, !value.isEmpty else {
                return
            }
            rows.append((label, value))
        }
        append("查询类型", record.kind.title)
        append("WHOIS 服务器", record.queriedServer ?? "自动跟随注册局")
        append("注册商", record.registrar)
        append("注册机构", record.organization)
        append("网络名称", record.networkName)
        append("网络范围", record.networkRange)
        append("ASN", record.asn)
        append("国家 / 地区", record.country)
        append("创建时间", record.createdAt)
        append("更新时间", record.updatedAt)
        append("到期时间", record.expiresAt)
        append("Abuse 邮箱", record.abuseEmail)
        append("引用服务器", record.referralServer)
        append("数据源", record.source)
        return rows
    }

    private func kindIcon(_ kind: WhoisQueryKind) -> String {
        switch kind {
        case .domain: "globe"
        case .ipv4, .ipv6: "network"
        case .asn: "building.2"
        case .unknown: "magnifyingglass"
        }
    }

    private func copyToPasteboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}

private struct WhoisHighlightCard: View {
    let title: String
    let value: String
    let detail: String
    let systemImage: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: systemImage)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .lineLimit(2)
                .minimumScaleFactor(0.72)
                .textSelection(.enabled)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(15)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
        .surfaceCard()
    }
}

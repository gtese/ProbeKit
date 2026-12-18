import AppKit
import ProbeKitCore
import SwiftUI

struct HeaderView: View {
    let model: ProbeKitModel

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.accentColor.opacity(0.12))
                Image(systemName: model.selectedTool.systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 2) {
                Text(model.selectedTool.title)
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                Text(model.selectedTool.subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if showsBadge {
                badge
            }

            if showsTargetField {
                HStack(spacing: 8) {
                    Image(systemName: "globe")
                        .foregroundStyle(.secondary)
                    TextField(
                        headerPlaceholder,
                        text: Binding(
                            get: { model.targetHost },
                            set: { model.targetHost = $0 }
                        )
                    )
                    .textFieldStyle(.plain)
                    .font(.system(.body, design: .monospaced))
                    .onSubmit {
                        model.startSelected()
                    }
                }
                .padding(.horizontal, 11)
                .frame(width: 270, height: 34)
                .background {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.1))
                }
            }

            Button {
                if model.isRunning {
                    model.cancel()
                } else {
                    model.startSelected()
                }
            } label: {
                HStack(spacing: 7) {
                    if model.isRunning {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "play.fill")
                    }
                    Text(actionTitle)
                }
                .frame(minWidth: 86)
            }
            .buttonStyle(.borderedProminent)
            .tint(model.isRunning ? .orange : .accentColor)
            .keyboardShortcut(.return, modifiers: [.command])
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }

    private var showsBadge: Bool {
        [.ping, .subnet, .dns, .geoIP, .bandwidth, .networkCalculator].contains(model.selectedTool)
    }

    private var showsTargetField: Bool {
        if model.selectedTool == .networkCalculator {
            return false
        }
        if model.selectedTool == .bandwidth, model.bandwidthMode == .server {
            return false
        }
        return ![.ping, .subnet, .interfaces].contains(model.selectedTool)
    }

    private var actionTitle: String {
        if model.isRunning {
            return L10n.t("取消", "Cancel")
        }
        switch model.selectedTool {
        case .whois: return L10n.t("开始查询", "Run Query")
        case .subnet: return L10n.t("开始扫描", "Start Scan")
        case .dns: return L10n.t("开始解析", "Resolve")
        case .geoIP: return L10n.t("查询归属地", "Locate IP")
        case .bandwidth:
            return model.bandwidthMode == .server
                ? L10n.t("启动服务端", "Start Server")
                : L10n.t("开始测速", "Start Test")
        case .networkCalculator: return L10n.t("计算", "Calculate")
        default: return L10n.t("开始探测", "Start")
        }
    }

    private var badge: some View {
        let badgeText: String
        let badgeIcon: String
        switch model.selectedTool {
        case .ping:
            badgeText = L10n.t("多目标实时 Ping", "Multi-target live Ping")
            badgeIcon = "dot.radiowaves.left.and.right"
        case .subnet:
            badgeText = L10n.t("IPv4 网段探测", "IPv4 subnet probe")
            badgeIcon = "square.grid.3x3.fill"
        case .dns:
            badgeText = L10n.t("权威直连可排除递归缓存", "Authoritative mode bypasses recursive cache")
            badgeIcon = "text.magnifyingglass"
        case .bandwidth:
            badgeText = L10n.t("原生 TCP 吞吐测试", "Native TCP throughput test")
            badgeIcon = "arrow.up.arrow.down.circle.fill"
        case .networkCalculator:
            badgeText = L10n.t("IPv4 掩码与有效 IP", "IPv4 masks & usable IPs")
            badgeIcon = "number.square.fill"
        default:
            badgeText = L10n.t("免费在线引擎", "Free online engines")
            badgeIcon = "mappin.and.ellipse"
        }
        return Label(badgeText, systemImage: badgeIcon)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.primary.opacity(0.045), in: Capsule())
    }

    private var headerPlaceholder: String {
        switch model.selectedTool {
        case .whois:
            L10n.t("域名、IP 或 ASN", "Domain, IP or ASN")
        case .dns:
            L10n.t("域名，例如 example.com", "Domain, e.g. example.com")
        case .geoIP:
            L10n.t("IP 或域名（留空查当前公网 IP）", "IP or domain (blank = current public IP)")
        case .bandwidth:
            L10n.t("服务端 IP 或域名", "Server IP or domain")
        default:
            L10n.t("域名或 IP", "Domain or IP")
        }
    }
}

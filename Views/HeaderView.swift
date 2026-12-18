import AppKit
import MacNetworkToolCore
import SwiftUI

struct HeaderView: View {
    let model: MacNetworkToolModel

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
                    Text(
                        model.isRunning
                            ? L10n.t("取消", "Cancel")
                            : (
                                model.selectedTool == .whois
                                    ? L10n.t("开始查询", "Run Query")
                                    : (
                                        model.selectedTool == .subnet
                                            ? L10n.t("开始扫描", "Start Scan")
                                            : (
                                                model.selectedTool == .dns
                                                    ? L10n.t("开始解析", "Resolve")
                                                    : (
                                                        model.selectedTool == .geoIP
                                                            ? L10n.t("查询归属地", "Locate IP")
                                                            : L10n.t("开始探测", "Start")
                                                    )
                                            )
                                    )
                            )
                    )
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
        [.ping, .subnet, .dns, .geoIP].contains(model.selectedTool)
    }

    private var showsTargetField: Bool {
        ![.ping, .subnet, .interfaces].contains(model.selectedTool)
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
            L10n.t("IP（留空查当前公网 IP）", "IP (blank = current public IP)")
        default:
            L10n.t("域名或 IP", "Domain or IP")
        }
    }
}

import MacNetworkToolCore
import SwiftUI

struct SidebarView: View {
    let model: MacNetworkToolModel

    private var selection: Binding<DiagnosticTool?> {
        Binding(
            get: { model.selectedTool },
            set: { newValue in
                if let newValue {
                    model.selectedTool = newValue
                }
            }
        )
    }

    var body: some View {
        List(DiagnosticTool.allCases, selection: selection) { tool in
            HStack(spacing: 11) {
                Image(systemName: tool.systemImage)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(iconColor(for: tool))
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tool.title)
                        .font(.callout.weight(.medium))
                    Text(tool.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.vertical, 5)
            .tag(tool)
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.accentColor.gradient)
                    Image(systemName: "waveform.path.ecg.rectangle")
                        .foregroundStyle(.white)
                        .font(.system(size: 17, weight: .semibold))
                }
                .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Mac Network Tool")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                    Text(L10n.t("网络诊断工作台", "Network Diagnostics"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 8)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Divider()
                Picker(
                    "Language",
                    selection: Binding(
                        get: { model.language },
                        set: { language in
                            model.language = language
                            L10n.language = language
                        }
                    )
                ) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.title).tag(language)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                HStack(spacing: 8) {
                    Image(systemName: "person.crop.circle.fill")
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Linyiyao")
                            .font(.caption.weight(.semibold))
                        Text(L10n.t("作者 · v1.1.0", "Author · v1.1.0"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Link(
                        destination: URL(string: "https://github.com/gtese")!
                    ) {
                        Image(systemName: "link")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("GitHub · Linyiyao")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
        }
    }

    private func iconColor(for tool: DiagnosticTool) -> Color {
        switch tool {
        case .ping: .green
        case .ports: .blue
        case .serviceAuth: .teal
        case .whois: .indigo
        case .dns: .mint
        case .geoIP: .red
        case .bandwidth: .blue
        case .subnet: .cyan
        case .networkCalculator: .yellow
        case .route: .orange
        case .interfaces: .purple
        }
    }
}

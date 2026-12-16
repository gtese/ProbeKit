import NetProbeCore
import SwiftUI

struct SidebarView: View {
    let model: NetProbeModel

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
                    Text("NetProbe")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                    Text("网络诊断工作台")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 8)
        }
    }

    private func iconColor(for tool: DiagnosticTool) -> Color {
        switch tool {
        case .ping: .green
        case .ports: .blue
        case .serviceAuth: .teal
        case .whois: .indigo
        case .subnet: .cyan
        case .route: .orange
        case .interfaces: .purple
        }
    }
}

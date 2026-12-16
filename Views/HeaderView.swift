import AppKit
import NetProbeCore
import SwiftUI

struct HeaderView: View {
    let model: NetProbeModel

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

            if model.selectedTool == .ping {
                Label("多目标实时 Ping", systemImage: "dot.radiowaves.left.and.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.primary.opacity(0.045), in: Capsule())
            } else if model.selectedTool == .subnet {
                Label("IPv4 网段探测", systemImage: "square.grid.3x3.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.primary.opacity(0.045), in: Capsule())
            } else if model.selectedTool != .interfaces {
                HStack(spacing: 8) {
                    Image(systemName: "globe")
                        .foregroundStyle(.secondary)
                    TextField(
                        model.selectedTool == .whois
                            ? "域名、IP 或 ASN"
                            : "域名或 IP",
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
                            ? "取消"
                            : (
                                model.selectedTool == .whois
                                    ? "开始查询"
                                    : (model.selectedTool == .subnet ? "开始扫描" : "开始探测")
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
}

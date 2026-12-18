import AppKit
import MacNetworkToolCore
import SwiftUI

struct NetworkCalculatorView: View {
    let model: MacNetworkToolModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                inputs

                if let error = model.networkCalculatorError {
                    ErrorBanner(message: error)
                }

                if let result = model.networkCalculation {
                    if let design = model.networkDesign {
                        designBanner(design)
                    }
                    hero(result)
                    highlights(result)
                    details(result)
                } else {
                    EmptyProbeView(
                        systemImage: "number.square.fill",
                        title: L10n.t("IPv4 网络位与子网掩码计算", "IPv4 Network Bits & Subnet Mask Calculator"),
                        detail: L10n.t(
                            "输入 IPv4 地址，以及 /24 或 255.255.255.0 形式的掩码，计算网络地址、广播地址和可用 IP 范围；也可输入期望主机数自动反推最合适的掩码。",
                            "Enter an IPv4 address and a mask such as /24 or 255.255.255.0 to calculate network, broadcast and usable IP ranges. You can also enter desired hosts to recommend the best mask."
                        )
                    )
                    .frame(minHeight: 360)
                }
            }
            .padding(24)
        }
    }

    private var inputs: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom, spacing: 12) {
                field(
                    L10n.t("IPv4 地址", "IPv4 Address"),
                    placeholder: "192.168.1.10",
                    text: Binding(
                        get: { model.networkCalculatorIP },
                        set: { model.networkCalculatorIP = $0 }
                    )
                )
                .frame(maxWidth: 260)

                field(
                    L10n.t("子网掩码或前缀", "Subnet Mask or Prefix"),
                    placeholder: "255.255.255.0 / /24",
                    text: Binding(
                        get: { model.networkCalculatorMask },
                        set: { model.networkCalculatorMask = $0 }
                    )
                )
                .frame(maxWidth: 280)

                Button {
                    model.calculateNetworkMask()
                } label: {
                    Label(L10n.t("计算掩码", "Calculate Mask"), systemImage: "equal.circle.fill")
                }
                .buttonStyle(.borderedProminent)
                .onSubmit {
                    model.calculateNetworkMask()
                }
            }

            Divider()

            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.t("按期望主机数设计掩码", "Design Mask by Desired Hosts"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    HStack {
                        TextField(
                            "254",
                            value: Binding(
                                get: { model.networkCalculatorDesiredHosts },
                                set: { model.networkCalculatorDesiredHosts = $0 }
                            ),
                            format: .number
                        )
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .frame(width: 130)
                        Text(L10n.t("台有效主机", "usable hosts"))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                Button {
                    model.designNetworkMask()
                } label: {
                    Label(L10n.t("反推最合适掩码", "Recommend Mask"), systemImage: "wand.and.stars")
                }
                .buttonStyle(.bordered)
                Text(
                    L10n.t(
                        "按传统子网计算：网络地址和广播地址不计入有效主机，/31 与 /32 例外。",
                        "Uses traditional subnets where network and broadcast are excluded, except /31 and /32."
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding(15)
        .surfaceCard()
    }

    private func field(
        _ title: String,
        placeholder: String,
        text: Binding<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            TextField(L10n.translate(placeholder), text: text)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
                .onSubmit {
                    model.calculateNetworkMask()
                }
        }
    }

    private func designBanner(_ design: IPv4MaskDesign) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "wand.and.stars")
                .foregroundStyle(.orange)
                .font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text(
                    L10n.t(
                        "支持约 \(design.desiredHosts) 台有效主机的最合适掩码",
                        "Best mask for about \(design.desiredHosts) usable hosts"
                    )
                )
                .font(.headline)
                Text(
                    L10n.t(
                        "推荐 /\(design.calculation.prefix) · \(design.calculation.subnetMask) · 可用 \(design.calculation.usableAddresses) 个",
                        "Recommended /\(design.calculation.prefix) · \(design.calculation.subnetMask) · \(design.calculation.usableAddresses) usable"
                    )
                )
                .font(.callout.monospaced())
                .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.orange.opacity(0.09))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.25))
        )
    }

    private func hero(_ result: IPv4SubnetCalculation) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.yellow.opacity(0.16))
                Image(systemName: "number.square.fill")
                    .font(.system(size: 21, weight: .semibold))
                    .foregroundStyle(.orange)
            }
            .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("\(result.ipAddress)/\(result.prefix)")
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                    Text("Class \(result.addressClass)")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.1), in: Capsule())
                    Text(result.scope)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                Text("\(result.subnetMask) · Wildcard \(result.wildcardMask)")
                    .font(.system(.callout, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                copy("\(result.ipAddress)/\(result.prefix)\n\(result.subnetMask)\n\(result.networkAddress) - \(result.broadcastAddress)")
            } label: {
                Label(L10n.t("复制结果", "Copy Result"), systemImage: "doc.on.doc")
            }
            .buttonStyle(.bordered)
        }
        .padding(16)
        .surfaceCard()
    }

    private func highlights(_ result: IPv4SubnetCalculation) -> some View {
        HStack(spacing: 12) {
            MetricCard(
                title: L10n.t("网络地址", "Network Address"),
                value: result.networkAddress,
                detail: "/\(result.prefix)",
                systemImage: "network",
                tint: .blue
            )
            MetricCard(
                title: L10n.t("广播地址", "Broadcast Address"),
                value: result.broadcastAddress,
                detail: L10n.t("子网末地址", "Last subnet address"),
                systemImage: "antenna.radiowaves.left.and.right",
                tint: .orange
            )
            MetricCard(
                title: L10n.t("有效 IP 数量", "Usable IPs"),
                value: "\(result.usableAddresses)",
                detail: L10n.t("总地址 \(result.totalAddresses) 个", "\(result.totalAddresses) total addresses"),
                systemImage: "checkmark.circle",
                tint: .green
            )
            MetricCard(
                title: L10n.t("子网掩码", "Subnet Mask"),
                value: result.subnetMask,
                detail: L10n.t("反掩码 \(result.wildcardMask)", "Wildcard \(result.wildcardMask)"),
                systemImage: "square.grid.4x3.fill",
                tint: .purple
            )
        }
    }

    private func details(_ result: IPv4SubnetCalculation) -> some View {
        let rows: [(String, String)] = [
            (L10n.t("首个有效 IP", "First Usable IP"), result.firstUsableAddress),
            (L10n.t("最后有效 IP", "Last Usable IP"), result.lastUsableAddress),
            (L10n.t("网络地址", "Network Address"), result.networkAddress),
            (L10n.t("广播地址", "Broadcast Address"), result.broadcastAddress),
            (L10n.t("总地址数", "Total Addresses"), "\(result.totalAddresses)"),
            (L10n.t("有效主机数", "Usable Hosts"), "\(result.usableAddresses)"),
            (L10n.t("地址类别", "Address Class"), result.addressClass),
            (L10n.t("地址范围", "Address Scope"), result.scope),
            (L10n.t("IP 二进制", "IP Binary"), result.binaryIP),
            (L10n.t("掩码二进制", "Mask Binary"), result.binaryMask),
            (L10n.t("网络位", "Network Bits"), result.binaryNetwork)
        ]
        return VStack(alignment: .leading, spacing: 0) {
            Text(L10n.t("详细结果", "Detailed Results"))
                .font(.headline)
                .padding(.bottom, 8)
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    Divider()
                }
                HStack(alignment: .top, spacing: 14) {
                    Text(row.0)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 125, alignment: .leading)
                    Text(row.1)
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                    Spacer()
                }
                .padding(.vertical, 8)
            }
        }
        .padding(15)
        .surfaceCard()
    }

    private func copy(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}

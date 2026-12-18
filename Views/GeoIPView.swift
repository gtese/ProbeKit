import AppKit
import MacNetworkToolCore
import SwiftUI

struct GeoIPView: View {
    let model: MacNetworkToolModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                controls

                if let error = model.geoIPError {
                    ErrorBanner(message: error)
                }
                if let error = model.interactionError {
                    ErrorBanner(message: error)
                }

                if let result = model.geoIPResult {
                    resultHero(result)
                    highlights(result)
                    details(result)
                } else if model.isRunning, model.activeTool == .geoIP {
                    VStack(spacing: 14) {
                        ProgressView()
                            .controlSize(.large)
                        Text(
                            model.targetHost.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? L10n.t("正在查询当前公网 IP 归属地", "Locating your public IP")
                                : L10n.t(
                                    "正在查询 \(model.targetHost) 归属地",
                                    "Locating \(model.targetHost)"
                                )
                        )
                        .font(.headline)
                        Text("ipwho.is → ipapi.co")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 340)
                    .surfaceCard()
                } else {
                    EmptyProbeView(
                        systemImage: "mappin.and.ellipse",
                        title: L10n.t("IP 归属地与运营商查询", "IP geolocation and ISP lookup"),
                        detail: L10n.t(
                            "在右上角输入 IPv4 或 IPv6；留空后点击“查询归属地”可自动识别当前公网 IP。查询使用无需密钥的免费在线接口。",
                            "Enter an IPv4 or IPv6 address in the upper-right field, or leave it empty and run the lookup to detect your public IP. Uses free online APIs without keys."
                        )
                    )
                    .frame(minHeight: 380)
                }
            }
            .padding(24)
        }
    }

    private var controls: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.red.opacity(0.11))
                Image(systemName: "globe.americas.fill")
                    .foregroundStyle(.red)
            }
            .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.t("免费 IP 归属地查询", "Free IP Geolocation"))
                    .font(.callout.weight(.semibold))
                Text(
                    L10n.t(
                        "主引擎 ipwho.is，失败时自动回退 ipapi.co；无需 API 密钥。结果为第三方估算，适合诊断参考。",
                        "Primary engine ipwho.is with automatic ipapi.co fallback. No API key required. Third-party estimates are for diagnostic reference."
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            if let result = model.geoIPResult {
                Text(result.provider)
                    .font(.caption.monospaced().weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.red.opacity(0.09), in: Capsule())
            }
        }
        .padding(15)
        .surfaceCard()
    }

    private func resultHero(_ result: GeoIPResult) -> some View {
        HStack(spacing: 15) {
            Text(flag(result.countryCode))
                .font(.system(size: 38))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 9) {
                    Text(result.ip)
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                        .textSelection(.enabled)
                    Text(IPAddressClassifier.classify(result.ip).rawValue)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.red.opacity(0.09), in: Capsule())
                }
                Text(locationLine(result))
                    .font(.headline)
                Text(result.isp.isEmpty ? result.organization : result.isp)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                copySummary(result)
            } label: {
                Label(L10n.t("复制摘要", "Copy Summary"), systemImage: "doc.on.doc")
            }
            .buttonStyle(.bordered)
        }
        .padding(17)
        .surfaceCard()
    }

    private func highlights(_ result: GeoIPResult) -> some View {
        HStack(spacing: 12) {
            GeoHighlightCard(
                title: L10n.t("国家 / 地区", "Country / Region"),
                value: result.country.isEmpty ? result.countryCode : result.country,
                detail: [result.region, result.city].filter { !$0.isEmpty }.joined(separator: " · "),
                icon: "flag.fill",
                tint: .red
            )
            GeoHighlightCard(
                title: L10n.t("运营商 ISP", "ISP"),
                value: result.isp.isEmpty ? "—" : result.isp,
                detail: result.provider,
                icon: "building.2.fill",
                tint: .blue
            )
            GeoHighlightCard(
                title: "ASN",
                value: result.asn.isEmpty ? "—" : result.asn,
                detail: result.organization,
                icon: "network",
                tint: .indigo
            )
            GeoHighlightCard(
                title: L10n.t("时区", "Timezone"),
                value: result.timezone.isEmpty ? "—" : result.timezone,
                detail: coordinateText(result),
                icon: "clock.fill",
                tint: .green
            )
        }
    }

    private func details(_ result: GeoIPResult) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L10n.t("位置与网络详情", "Location & Network Details"))
                .font(.headline)
                .padding(.bottom, 8)
            ForEach(Array(detailRows(result).enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    Divider()
                }
                HStack(alignment: .top, spacing: 14) {
                    Text(row.label)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 120, alignment: .leading)
                    Text(row.value.isEmpty ? "—" : row.value)
                        .font(.callout)
                        .textSelection(.enabled)
                    Spacer()
                }
                .padding(.vertical, 9)
            }
            Text(
                L10n.t(
                    "提示：IP 归属地通常精确到城市或运营商，不代表设备位置；VPN、代理和移动网络会改变结果。",
                    "Note: IP geolocation is approximate and often city- or ISP-level. VPNs, proxies and mobile networks can change results."
                )
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.top, 8)
        }
        .padding(15)
        .surfaceCard()
    }

    private func detailRows(_ result: GeoIPResult) -> [(label: String, value: String)] {
        [
            (L10n.t("IP 地址", "IP address"), result.ip),
            (L10n.t("国家", "Country"), result.country),
            (L10n.t("国家代码", "Country code"), result.countryCode),
            (L10n.t("省 / 州", "Region"), result.region),
            (L10n.t("城市", "City"), result.city),
            ("ISP", result.isp),
            (L10n.t("组织", "Organization"), result.organization),
            ("ASN", result.asn),
            (L10n.t("经纬度", "Coordinates"), coordinateText(result)),
            (L10n.t("时区", "Timezone"), result.timezone),
            (L10n.t("数据提供方", "Provider"), result.provider)
        ]
    }

    private func locationLine(_ result: GeoIPResult) -> String {
        let values = [result.country, result.region, result.city].filter { !$0.isEmpty }
        return values.isEmpty ? L10n.t("位置未知", "Unknown location") : values.joined(separator: " · ")
    }

    private func coordinateText(_ result: GeoIPResult) -> String {
        guard let latitude = result.latitude, let longitude = result.longitude else {
            return ""
        }
        return String(format: "%.4f, %.4f", latitude, longitude)
    }

    private func flag(_ countryCode: String) -> String {
        let code = countryCode.uppercased()
        guard code.count == 2, code.unicodeScalars.allSatisfy({
            (65...90).contains($0.value)
        }) else {
            return "🌐"
        }
        let base: UInt32 = 0x1F1E6
        let scalars = code.unicodeScalars.compactMap { scalar -> UnicodeScalar? in
            UnicodeScalar(base + scalar.value - 65)
        }
        return String(String.UnicodeScalarView(scalars))
    }

    private func copySummary(_ result: GeoIPResult) {
        let text = [
            "IP: \(result.ip)",
            "\(L10n.t("位置", "Location")): \(locationLine(result))",
            "ISP: \(result.isp)",
            "ASN: \(result.asn)",
            "\(L10n.t("组织", "Organization")): \(result.organization)",
            "\(L10n.t("经纬度", "Coordinates")): \(coordinateText(result))",
            "\(L10n.t("时区", "Timezone")): \(result.timezone)",
            "\(L10n.t("数据提供方", "Provider")): \(result.provider)"
        ].joined(separator: "\n")
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
}

private struct GeoHighlightCard: View {
    let title: String
    let value: String
    let detail: String
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
        .surfaceCard()
    }
}

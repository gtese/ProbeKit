import Foundation

public enum PortScanMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case common
    case services
    case wellKnown
    case all
    case custom

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .common: L10n.t("常见", "Common")
        case .services: L10n.t("服务", "Services")
        case .wellKnown: "1–1024"
        case .all: L10n.t("全端口", "All")
        case .custom: L10n.t("自定义", "Custom")
        }
    }
}

public struct PortScanPlan: Equatable, Sendable {
    public let mode: PortScanMode
    public let ports: [UInt16]
    public let onlyDetected: Bool
    public let maxConcurrency: Int
    public let timeoutSeconds: Double
}

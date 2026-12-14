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
        case .common: "常见"
        case .services: "服务"
        case .wellKnown: "1–1024"
        case .all: "全端口"
        case .custom: "自定义"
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

import Foundation

public enum TransportProtocol: String, CaseIterable, Identifiable, Codable, Sendable {
    case tcp = "TCP"
    case udp = "UDP"

    public var id: String { rawValue }
}

public enum TCPProbeOutcome: String, Codable, Sendable {
    case open
    case refused
    case timeout
    case unreachable

    public var title: String {
        switch self {
        case .open: L10n.t("开放", "Open")
        case .refused: L10n.t("已拒绝", "Refused")
        case .timeout: L10n.t("超时 / 过滤", "Timeout / Filtered")
        case .unreachable: L10n.t("不可达", "Unreachable")
        }
    }
}

public enum UDPProbeOutcome: String, Codable, Sendable {
    case response
    case unreachable
    case noResponse
    case failed

    public var title: String {
        switch self {
        case .response: L10n.t("收到响应", "Response received")
        case .unreachable: L10n.t("端口不可达", "Port unreachable")
        case .noResponse: L10n.t("无响应 / 无法确认", "No response / Inconclusive")
        case .failed: L10n.t("探测失败", "Probe failed")
        }
    }

    public var isConclusive: Bool {
        self == .response || self == .unreachable || self == .failed
    }
}

public struct PortProbeResult: Identifiable, Codable, Equatable, Sendable {
    public let port: UInt16
    public let transport: TransportProtocol
    public let outcome: String
    public let latencyMilliseconds: Double?
    public let detail: String

    public var id: String { "\(transport.rawValue)-\(port)" }

    public var isDetected: Bool {
        switch transport {
        case .tcp:
            outcome == TCPProbeOutcome.open.title
        case .udp:
            outcome == UDPProbeOutcome.response.title
        }
    }

    public init(
        port: UInt16,
        transport: TransportProtocol,
        outcome: String,
        latencyMilliseconds: Double?,
        detail: String
    ) {
        self.port = port
        self.transport = transport
        self.outcome = outcome
        self.latencyMilliseconds = latencyMilliseconds
        self.detail = detail
    }
}

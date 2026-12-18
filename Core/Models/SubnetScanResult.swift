import Foundation

public enum SubnetScanMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case alive
    case ports

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .alive: L10n.t("IP 存活", "Host alive")
        case .ports: L10n.t("端口开放", "Open ports")
        }
    }
}

public enum SubnetTargetStatus: String, Equatable, Sendable {
    case pending
    case scanning
    case detected
    case notDetected
    case cancelled
}

public struct SubnetTargetState: Identifiable, Equatable, Sendable {
    public let address: String
    public internal(set) var status: SubnetTargetStatus
    public internal(set) var openPorts: [UInt16]
    public internal(set) var latencyMilliseconds: Double?
    public internal(set) var detail: String?

    public var id: String { address }

    public init(address: String) {
        self.address = address
        status = .pending
        openPorts = []
        latencyMilliseconds = nil
        detail = nil
    }
}

public struct SubnetScanRequest: Equatable, Sendable {
    public let targets: [String]
    public let mode: SubnetScanMode
    public let ports: [UInt16]
    public let timeoutSeconds: Double

    public init(
        targets: [String],
        mode: SubnetScanMode,
        ports: [UInt16] = [],
        timeoutSeconds: Double
    ) {
        self.targets = targets
        self.mode = mode
        self.ports = ports
        self.timeoutSeconds = timeoutSeconds
    }
}

public struct SubnetScanResult: Equatable, Sendable {
    public let address: String
    public let detected: Bool
    public let openPorts: [UInt16]
    public let latencyMilliseconds: Double?
    public let detail: String

    public init(
        address: String,
        detected: Bool,
        openPorts: [UInt16],
        latencyMilliseconds: Double?,
        detail: String
    ) {
        self.address = address
        self.detected = detected
        self.openPorts = openPorts
        self.latencyMilliseconds = latencyMilliseconds
        self.detail = detail
    }
}

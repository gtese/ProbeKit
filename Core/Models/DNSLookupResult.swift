import Foundation

public enum DNSRecordType: String, CaseIterable, Identifiable, Codable, Sendable {
    case a = "A"
    case aaaa = "AAAA"
    case cname = "CNAME"
    case mx = "MX"
    case ns = "NS"
    case txt = "TXT"

    public var id: String { rawValue }
}

public enum DNSLookupMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case normal
    case authoritative

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .normal: L10n.t("标准递归", "Recursive")
        case .authoritative: L10n.t("权威直连（排除缓存）", "Authoritative (no cache)")
        }
    }
}

public enum DNSWatchDuration: Double, CaseIterable, Identifiable, Codable, Sendable {
    case seconds30 = 30
    case minutes5 = 300
    case minutes30 = 1_800

    public var id: Double { rawValue }

    public var title: String {
        switch self {
        case .seconds30: L10n.t("30 秒", "30 seconds")
        case .minutes5: L10n.t("5 分钟", "5 minutes")
        case .minutes30: L10n.t("30 分钟", "30 minutes")
        }
    }
}

public struct DNSRecord: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let name: String
    public let type: DNSRecordType
    public let ttl: Int
    public let value: String

    public var id: String {
        "\(type.rawValue)|\(name.lowercased())|\(value.lowercased())"
    }

    public init(name: String, type: DNSRecordType, ttl: Int, value: String) {
        self.name = name
        self.type = type
        self.ttl = ttl
        self.value = value
    }
}

public struct DNSLookupResult: Equatable, Sendable {
    public let domain: String
    public let mode: DNSLookupMode
    public let records: [DNSRecord]
    public let servers: [String]
    public let queriedAt: Date
    public let durationMilliseconds: Double

    public init(
        domain: String,
        mode: DNSLookupMode,
        records: [DNSRecord],
        servers: [String],
        queriedAt: Date = Date(),
        durationMilliseconds: Double
    ) {
        self.domain = domain
        self.mode = mode
        self.records = records
        self.servers = servers
        self.queriedAt = queriedAt
        self.durationMilliseconds = durationMilliseconds
    }
}

public struct DNSObservation: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let index: Int
    public let timestamp: Date
    public let records: [DNSRecord]
    public let servers: [String]
    public let durationMilliseconds: Double
    public let changed: Bool

    public init(
        id: UUID = UUID(),
        index: Int,
        timestamp: Date,
        records: [DNSRecord],
        servers: [String],
        durationMilliseconds: Double,
        changed: Bool
    ) {
        self.id = id
        self.index = index
        self.timestamp = timestamp
        self.records = records
        self.servers = servers
        self.durationMilliseconds = durationMilliseconds
        self.changed = changed
    }
}

public struct DNSWatchSample: Equatable, Sendable {
    public let iteration: Int
    public let result: DNSLookupResult

    public init(iteration: Int, result: DNSLookupResult) {
        self.iteration = iteration
        self.result = result
    }
}

import Foundation

public enum WhoisQueryKind: String, Codable, Equatable, Sendable {
    case domain
    case ipv4
    case ipv6
    case asn
    case unknown

    public var title: String {
        switch self {
        case .domain: L10n.t("域名", "Domain")
        case .ipv4: "IPv4"
        case .ipv6: "IPv6"
        case .asn: "ASN"
        case .unknown: L10n.t("通用查询", "General")
        }
    }
}

public struct WhoisRecord: Equatable, Sendable {
    public let query: String
    public let kind: WhoisQueryKind
    public let queriedServer: String?
    public let referralServer: String?
    public let registrar: String?
    public let organization: String?
    public let networkName: String?
    public let networkRange: String?
    public let asn: String?
    public let country: String?
    public let abuseEmail: String?
    public let createdAt: String?
    public let updatedAt: String?
    public let expiresAt: String?
    public let nameServers: [String]
    public let statuses: [String]
    public let source: String?
    public let rawText: String
    public let fetchedAt: Date

    public init(
        query: String,
        kind: WhoisQueryKind,
        queriedServer: String?,
        referralServer: String?,
        registrar: String?,
        organization: String?,
        networkName: String?,
        networkRange: String?,
        asn: String?,
        country: String?,
        abuseEmail: String?,
        createdAt: String?,
        updatedAt: String?,
        expiresAt: String?,
        nameServers: [String],
        statuses: [String],
        source: String?,
        rawText: String,
        fetchedAt: Date = Date()
    ) {
        self.query = query
        self.kind = kind
        self.queriedServer = queriedServer
        self.referralServer = referralServer
        self.registrar = registrar
        self.organization = organization
        self.networkName = networkName
        self.networkRange = networkRange
        self.asn = asn
        self.country = country
        self.abuseEmail = abuseEmail
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.expiresAt = expiresAt
        self.nameServers = nameServers
        self.statuses = statuses
        self.source = source
        self.rawText = rawText
        self.fetchedAt = fetchedAt
    }
}

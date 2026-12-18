import Darwin
import Foundation

public enum IPAddressFamily: String, Codable, Equatable, Sendable {
    case ipv4 = "IPv4"
    case ipv6 = "IPv6"
    case unknown = "IP"
}

public enum IPAddressClassifier {
    public static func classify(_ input: String) -> IPAddressFamily {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        var ipv4 = in_addr()
        if value.withCString({ inet_pton(AF_INET, $0, &ipv4) }) == 1 {
            return .ipv4
        }
        var ipv6 = in6_addr()
        if value.withCString({ inet_pton(AF_INET6, $0, &ipv6) }) == 1 {
            return .ipv6
        }
        return .unknown
    }

    public static func isValid(_ input: String) -> Bool {
        classify(input) != .unknown
    }
}

public struct PublicIPResult: Equatable, Sendable {
    public let address: String
    public let family: IPAddressFamily
    public let provider: String
    public let fetchedAt: Date

    public init(
        address: String,
        family: IPAddressFamily,
        provider: String,
        fetchedAt: Date = Date()
    ) {
        self.address = address
        self.family = family
        self.provider = provider
        self.fetchedAt = fetchedAt
    }
}

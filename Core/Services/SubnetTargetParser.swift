import Foundation

public enum SubnetSpecError: Error, LocalizedError, Equatable, Sendable {
    case empty
    case invalidIPv4(String)
    case invalidPrefix(Int)
    case reversedRange
    case tooManyHosts(Int)

    public var errorDescription: String? {
        switch self {
        case .empty:
            L10n.t(
                "请输入 IPv4 网段，例如 192.168.1.0/24 或 192.168.1.1-192.168.1.254。",
                "Enter an IPv4 subnet, e.g. 192.168.1.0/24 or 192.168.1.1-192.168.1.254."
            )
        case let .invalidIPv4(value):
            L10n.t("无法识别 IPv4 地址“\(value)”。", "Invalid IPv4 address “\(value)”.")
        case let .invalidPrefix(prefix):
            L10n.t(
                "IPv4 前缀长度 \(prefix) 无效，应为 0–32。",
                "Invalid IPv4 prefix length \(prefix). Expected 0–32."
            )
        case .reversedRange:
            L10n.t("地址范围起点不能大于终点。", "Range start must not exceed range end.")
        case let .tooManyHosts(count):
            L10n.t(
                "该范围包含 \(count) 个地址，网段扫描单次最多支持 \(SubnetTargetParser.maximumHosts) 个。",
                "This range contains \(count) addresses. A subnet scan supports at most \(SubnetTargetParser.maximumHosts)."
            )
        }
    }
}

public enum SubnetTargetParser {
    public static let maximumHosts = 1_024
    public static let maximumPorts = 16

    public static func parse(_ input: String) -> Result<[String], SubnetSpecError> {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else {
            return .failure(.empty)
        }

        if value.contains("/") {
            return parseCIDR(value)
        }
        if value.contains("-") {
            return parseRange(value)
        }
        guard let address = parseIPv4(value) else {
            return .failure(.invalidIPv4(value))
        }
        return .success([formatIPv4(address)])
    }

    private static func parseCIDR(
        _ input: String
    ) -> Result<[String], SubnetSpecError> {
        let parts = input.split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2 else {
            return .failure(.invalidIPv4(input))
        }
        let addressText = String(parts[0])
        guard let address = parseIPv4(addressText) else {
            return .failure(.invalidIPv4(addressText))
        }
        guard
            let prefix = Int(parts[1]),
            (0...32).contains(prefix)
        else {
            return .failure(.invalidPrefix(Int(parts[1]) ?? -1))
        }

        let hostBits = 32 - prefix
        let total = UInt64(1) << UInt64(hostBits)
        let usableCount = prefix <= 30 ? total - 2 : total
        guard usableCount <= UInt64(maximumHosts) else {
            return .failure(.tooManyHosts(Int(min(usableCount, UInt64(Int.max)))))
        }
        let mask: UInt32 = prefix == 0
            ? 0
            : UInt32.max << UInt32(hostBits)
        let network = address & mask
        var first = UInt64(network)
        var last = UInt64(network) + total - 1
        if prefix <= 30 {
            first += 1
            last -= 1
        }
        return addresses(first: UInt32(first), through: UInt32(last))
    }

    private static func parseRange(
        _ input: String
    ) -> Result<[String], SubnetSpecError> {
        let parts = input.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2 else {
            return .failure(.invalidIPv4(input))
        }
        let startText = parts[0].trimmingCharacters(in: .whitespaces)
        let endText = parts[1].trimmingCharacters(in: .whitespaces)
        guard let start = parseIPv4(startText) else {
            return .failure(.invalidIPv4(startText))
        }
        guard let end = parseIPv4(endText) else {
            return .failure(.invalidIPv4(endText))
        }
        guard start <= end else {
            return .failure(.reversedRange)
        }
        return addresses(first: start, through: end)
    }

    private static func addresses(
        first: UInt32,
        through last: UInt32
    ) -> Result<[String], SubnetSpecError> {
        let count = UInt64(last) - UInt64(first) + 1
        guard count <= UInt64(maximumHosts) else {
            return .failure(.tooManyHosts(Int(min(count, UInt64(Int.max)))))
        }
        let values = (0..<Int(count)).map {
            formatIPv4(first + UInt32($0))
        }
        return .success(values)
    }

    private static func parseIPv4(_ input: String) -> UInt32? {
        let parts = input.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else {
            return nil
        }
        var output: UInt32 = 0
        for part in parts {
            guard
                !part.isEmpty,
                part.allSatisfy(\.isNumber),
                let value = Int(part),
                (0...255).contains(value)
            else {
                return nil
            }
            output = (output << 8) | UInt32(value)
        }
        return output
    }

    private static func formatIPv4(_ value: UInt32) -> String {
        "\((value >> 24) & 0xFF).\((value >> 16) & 0xFF).\((value >> 8) & 0xFF).\(value & 0xFF)"
    }
}

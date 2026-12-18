import Foundation

public enum IPv4SubnetError: Error, LocalizedError, Equatable, Sendable {
    case invalidIP
    case invalidMask
    case invalidHostCount

    public var errorDescription: String? {
        switch self {
        case .invalidIP:
            L10n.t("请输入有效的 IPv4 地址。", "Enter a valid IPv4 address.")
        case .invalidMask:
            L10n.t(
                "请输入 /0–/32 前缀或连续的 IPv4 子网掩码，例如 255.255.255.0。",
                "Enter a /0–/32 prefix or a contiguous IPv4 mask such as 255.255.255.0."
            )
        case .invalidHostCount:
            L10n.t("期望主机数必须在 1–4294967294 之间。", "Desired hosts must be between 1 and 4,294,967,294.")
        }
    }
}

public struct IPv4SubnetCalculation: Equatable, Sendable {
    public let ipAddress: String
    public let prefix: Int
    public let subnetMask: String
    public let wildcardMask: String
    public let networkAddress: String
    public let broadcastAddress: String
    public let firstUsableAddress: String
    public let lastUsableAddress: String
    public let totalAddresses: UInt64
    public let usableAddresses: UInt64
    public let binaryIP: String
    public let binaryMask: String
    public let binaryNetwork: String
    public let addressClass: String
    public let scope: String
}

public struct IPv4MaskDesign: Equatable, Sendable {
    public let desiredHosts: Int
    public let calculation: IPv4SubnetCalculation
}

public enum IPv4SubnetCalculator {
    public static func calculate(
        ip input: String,
        mask maskInput: String
    ) -> Result<IPv4SubnetCalculation, IPv4SubnetError> {
        guard let ip = parseIPv4(input) else {
            return .failure(.invalidIP)
        }
        guard let prefix = parsePrefix(maskInput) else {
            return .failure(.invalidMask)
        }
        return .success(calculation(ip: ip, prefix: prefix, source: input.trimmingCharacters(in: .whitespacesAndNewlines)))
    }

    public static func design(
        ip input: String,
        desiredHosts: Int
    ) -> Result<IPv4MaskDesign, IPv4SubnetError> {
        guard let ip = parseIPv4(input) else {
            return .failure(.invalidIP)
        }
        guard let prefix = prefix(forHosts: desiredHosts) else {
            return .failure(.invalidHostCount)
        }
        return .success(
            IPv4MaskDesign(
                desiredHosts: desiredHosts,
                calculation: calculation(
                    ip: ip,
                    prefix: prefix,
                    source: input.trimmingCharacters(in: .whitespacesAndNewlines)
                )
            )
        )
    }

    public static func prefix(forHosts hosts: Int) -> Int? {
        guard hosts >= 1 else {
            return nil
        }
        if hosts == 1 {
            return 32
        }
        for prefix in stride(from: 30, through: 1, by: -1) {
            let usable = (UInt64(1) << UInt64(32 - prefix)) - 2
            if usable >= UInt64(hosts) {
                return prefix
            }
        }
        return nil
    }

    private static func calculation(
        ip: UInt32,
        prefix: Int,
        source: String
    ) -> IPv4SubnetCalculation {
        let hostBits = 32 - prefix
        let total = UInt64(1) << UInt64(hostBits)
        let mask: UInt32 = prefix == 0 ? 0 : UInt32.max << UInt32(hostBits)
        let network = ip & mask
        let broadcast64 = UInt64(network) + total - 1
        let broadcast = UInt32(broadcast64)
        let first: UInt32
        let last: UInt32
        let usable: UInt64
        if prefix <= 30 {
            first = network + 1
            last = broadcast - 1
            usable = total - 2
        } else {
            first = network
            last = broadcast
            usable = total
        }

        return IPv4SubnetCalculation(
            ipAddress: formatIPv4(ip),
            prefix: prefix,
            subnetMask: formatIPv4(mask),
            wildcardMask: formatIPv4(~mask),
            networkAddress: formatIPv4(network),
            broadcastAddress: formatIPv4(broadcast),
            firstUsableAddress: formatIPv4(first),
            lastUsableAddress: formatIPv4(last),
            totalAddresses: total,
            usableAddresses: usable,
            binaryIP: binary(ip),
            binaryMask: binary(mask),
            binaryNetwork: binary(network),
            addressClass: addressClass(ip),
            scope: scope(ip)
        )
    }

    private static func parsePrefix(_ input: String) -> Int? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let prefix = Int(value.hasPrefix("/") ? String(value.dropFirst()) : value),
           (0...32).contains(prefix) {
            return prefix
        }
        guard let mask = parseIPv4(value) else {
            return nil
        }
        let inverted = ~mask
        guard (inverted & inverted.addingReportingOverflow(1).partialValue) == 0 else {
            return nil
        }
        return mask.nonzeroBitCount
    }

    private static func parseIPv4(_ input: String) -> UInt32? {
        let parts = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else {
            return nil
        }
        var result: UInt32 = 0
        for part in parts {
            guard
                !part.isEmpty,
                part.allSatisfy(\.isNumber),
                let octet = Int(part),
                (0...255).contains(octet)
            else {
                return nil
            }
            result = (result << 8) | UInt32(octet)
        }
        return result
    }

    private static func formatIPv4(_ value: UInt32) -> String {
        "\((value >> 24) & 0xFF).\((value >> 16) & 0xFF).\((value >> 8) & 0xFF).\(value & 0xFF)"
    }

    private static func binary(_ value: UInt32) -> String {
        let raw = String(value, radix: 2)
        let padded = String(repeating: "0", count: 32 - raw.count) + raw
        return stride(from: 0, to: 32, by: 8).map { offset in
            let start = padded.index(padded.startIndex, offsetBy: offset)
            let end = padded.index(start, offsetBy: 8)
            return String(padded[start..<end])
        }.joined(separator: ".")
    }

    private static func addressClass(_ value: UInt32) -> String {
        let first = (value >> 24) & 0xFF
        switch first {
        case 1...126: return "A"
        case 127: return "A (Loopback)"
        case 128...191: return "B"
        case 192...223: return "C"
        case 224...239: return "D (Multicast)"
        default: return "E (Reserved)"
        }
    }

    private static func scope(_ value: UInt32) -> String {
        let first = (value >> 24) & 0xFF
        let second = (value >> 16) & 0xFF
        if first == 10
            || (first == 172 && (16...31).contains(second))
            || (first == 192 && second == 168) {
            return L10n.t("私有地址", "Private")
        }
        if first == 127 {
            return L10n.t("回环地址", "Loopback")
        }
        if first == 169 && second == 254 {
            return L10n.t("链路本地", "Link-local")
        }
        return L10n.t("公网地址", "Public")
    }
}

import Foundation

public struct RouteHop: Identifiable, Codable, Equatable, Sendable {
    public let number: Int
    public let addresses: [String]
    public let rtts: [Double]
    public let isTimeout: Bool

    public var id: Int { number }

    public init(
        number: Int,
        addresses: [String],
        rtts: [Double],
        isTimeout: Bool
    ) {
        self.number = number
        self.addresses = addresses
        self.rtts = rtts
        self.isTimeout = isTimeout
    }
}

public struct DefaultRoute: Codable, Equatable, Sendable {
    public let gateway: String
    public let interface: String
    public let mtu: Int?

    public init(gateway: String, interface: String, mtu: Int?) {
        self.gateway = gateway
        self.interface = interface
        self.mtu = mtu
    }
}

public enum DefaultRouteParser {
    public static func parse(_ output: String) -> DefaultRoute? {
        var gateway: String?
        var interface: String?

        for line in output.split(separator: "\n") {
            let parts = line.split(separator: ":", maxSplits: 1).map {
                $0.trimmingCharacters(in: .whitespaces)
            }
            guard parts.count == 2 else {
                continue
            }
            switch parts[0] {
            case "gateway":
                gateway = parts[1]
            case "interface":
                interface = parts[1]
            default:
                break
            }
        }

        guard let gateway, let interface else {
            return nil
        }

        let numericLines = output
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { line in
                let tokens = line.split(whereSeparator: \.isWhitespace)
                return tokens.count >= 4 && tokens.allSatisfy { Int($0) != nil }
            }
        let mtu = numericLines.last.flatMap { line -> Int? in
            let tokens = line.split(whereSeparator: \.isWhitespace)
            guard tokens.count >= 2 else {
                return nil
            }
            return Int(tokens[tokens.count - 2])
        }

        return DefaultRoute(gateway: gateway, interface: interface, mtu: mtu)
    }
}

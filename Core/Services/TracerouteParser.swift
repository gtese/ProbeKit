import Foundation

public enum TracerouteParser {
    public static func parse(_ output: String) -> [RouteHop] {
        output.split(separator: "\n").compactMap { rawLine in
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard
                let match = line.firstMatch(of: /^(\d+)\s+(.+)$/),
                let number = Int(match.1)
            else {
                return nil
            }

            let remainder = String(match.2)
            if remainder.contains("*") {
                return RouteHop(
                    number: number,
                    addresses: [],
                    rtts: [],
                    isTimeout: true
                )
            }

            let rtts = remainder.matches(of: /([0-9.]+)\s+ms/)
                .compactMap { Double($0.1) }
            let addresses = remainder
                .split(whereSeparator: \.isWhitespace)
                .map(String.init)
                .filter { token in
                    Double(token) == nil && token != "ms"
                }

            guard !addresses.isEmpty else {
                return nil
            }
            return RouteHop(
                number: number,
                addresses: addresses,
                rtts: rtts,
                isTimeout: false
            )
        }
    }
}

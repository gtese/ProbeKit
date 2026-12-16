import Darwin
import Foundation

public enum WhoisQueryClassifier {
    public static func classify(_ input: String) -> WhoisQueryKind {
        let query = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            return .unknown
        }

        if query.lowercased().hasPrefix("as"),
           query.dropFirst(2).allSatisfy(\.isNumber),
           query.count > 2 {
            return .asn
        }

        var ipv4 = in_addr()
        if query.withCString({ inet_pton(AF_INET, $0, &ipv4) }) == 1 {
            return .ipv4
        }

        var ipv6 = in6_addr()
        if query.withCString({ inet_pton(AF_INET6, $0, &ipv6) }) == 1 {
            return .ipv6
        }

        if query.contains("."), !query.contains(where: \.isWhitespace) {
            return .domain
        }
        return .unknown
    }
}

public enum WhoisParser {
    public static func parse(
        query: String,
        output: String,
        queriedServer: String? = nil,
        fetchedAt: Date = Date()
    ) -> WhoisRecord {
        let raw = output.trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = raw.components(separatedBy: .newlines)
        let detectedServer = queriedServer ?? serverHint(in: lines)
        let referralServer = firstValue(
            for: ["refer", "registrarwhoisserver", "whois"],
            in: lines
        ).map(cleanHost)

        return WhoisRecord(
            query: query,
            kind: WhoisQueryClassifier.classify(query),
            queriedServer: detectedServer,
            referralServer: referralServer,
            registrar: firstValue(
                for: ["registrar", "sponsoringregistrar"],
                in: lines
            ),
            organization: firstValue(
                for: [
                    "registrantorganization",
                    "registrantorg",
                    "orgname",
                    "organisation",
                    "organization",
                    "org"
                ],
                in: lines
            ),
            networkName: firstValue(
                for: ["asname", "netname", "networkname"],
                in: lines
            ),
            networkRange: lastValue(
                for: ["inet6num", "inetnum", "netrange", "cidr", "route"],
                in: lines
            ),
            asn: normalizedASN(
                firstValue(
                    for: ["autnum", "aut-num", "asnumber", "origin"],
                    in: lines
                )
            ),
            country: firstValue(
                for: ["registrantcountry", "country"],
                in: lines
            ),
            abuseEmail: firstValue(
                for: [
                    "registrarabusecontactemail",
                    "orgabusemail",
                    "abusemailbox",
                    "abuseemail"
                ],
                in: lines
            ),
            createdAt: firstValue(
                for: [
                    "creationdate",
                    "created",
                    "createdon",
                    "registrationtime",
                    "regdate"
                ],
                in: lines
            ),
            updatedAt: firstValue(
                for: [
                    "updateddate",
                    "lastmodified",
                    "lastupdated",
                    "changed",
                    "updated"
                ],
                in: lines
            ),
            expiresAt: firstValue(
                for: [
                    "registryexpirydate",
                    "registrarregistrationexpirationdate",
                    "expirationdate",
                    "expires",
                    "expiry"
                ],
                in: lines
            ),
            nameServers: allValues(
                for: ["nameserver", "nserver"],
                in: lines
            ).map(cleanHost),
            statuses: allValues(
                for: ["domainstatus", "status"],
                in: lines
            ).map(cleanStatus),
            source: lastValue(for: ["source"], in: lines),
            rawText: raw,
            fetchedAt: fetchedAt
        )
    }

    private static func firstValue(
        for keys: [String],
        in lines: [String]
    ) -> String? {
        for key in keys {
            for line in lines {
                if let value = value(for: key, in: line), !value.isEmpty {
                    return value
                }
            }
        }
        return nil
    }

    private static func allValues(
        for keys: [String],
        in lines: [String]
    ) -> [String] {
        var output: [String] = []
        var seen = Set<String>()
        for line in lines {
            for key in keys {
                if let value = value(for: key, in: line), !value.isEmpty {
                    let identity = value.lowercased()
                    if seen.insert(identity).inserted {
                        output.append(value)
                    }
                    break
                }
            }
        }
        return output
    }

    private static func lastValue(
        for keys: [String],
        in lines: [String]
    ) -> String? {
        for key in keys {
            for line in lines.reversed() {
                if let value = value(for: key, in: line), !value.isEmpty {
                    return value
                }
            }
        }
        return nil
    }

    private static func value(
        for normalizedKey: String,
        in line: String
    ) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard
            !trimmed.isEmpty,
            !trimmed.hasPrefix("%"),
            !trimmed.hasPrefix("#"),
            let separator = trimmed.firstIndex(of: ":")
        else {
            return nil
        }
        let key = trimmed[..<separator]
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }
        guard key == normalizedKey else {
            return nil
        }
        return trimmed[trimmed.index(after: separator)...]
            .trimmingCharacters(in: .whitespaces)
    }

    private static func serverHint(in lines: [String]) -> String? {
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("# whois.") {
                let server = trimmed.dropFirst(2)
                    .split(whereSeparator: \.isWhitespace)
                    .first
                if let server {
                    return cleanHost(String(server))
                }
            }
            if trimmed.hasPrefix("% This query was served by the "),
               let server = trimmed.split(separator: " ").first(
                where: { $0.lowercased().hasPrefix("whois.") }
               ) {
                return cleanHost(String(server))
            }
        }
        return nil
    }

    private static func cleanHost(_ input: String) -> String {
        var value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if let space = value.firstIndex(of: " ") {
            value = String(value[..<space])
        }
        while value.hasSuffix(".") {
            value.removeLast()
        }
        return value
    }

    private static func cleanStatus(_ input: String) -> String {
        input
            .split(whereSeparator: \.isWhitespace)
            .first
            .map(String.init) ?? input
    }

    private static func normalizedASN(_ input: String?) -> String? {
        guard let input else {
            return nil
        }
        let upper = input.uppercased()
        if upper.hasPrefix("AS") {
            return upper
        }
        if upper.allSatisfy(\.isNumber) {
            return "AS\(upper)"
        }
        return input
    }
}

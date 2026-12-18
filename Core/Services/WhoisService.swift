import Foundation

public struct WhoisService: Sendable {
    private let runner: CommandRunner

    public init(runner: CommandRunner = CommandRunner()) {
        self.runner = runner
    }

    public func lookup(
        query input: String,
        server serverInput: String = ""
    ) async throws -> WhoisRecord {
        let query = try Self.normalizedQuery(input)
        let server = try Self.normalizedServer(serverInput)
        let arguments = server.map {
            ["-h", $0, "--", query]
        } ?? ["--", query]

        let primary = try await runner.run(
            executable: "/usr/bin/whois",
            arguments: arguments
        )
        guard primary.status == 0 else {
            throw ProbeError.message(
                Self.errorMessage(primary.stderr, status: primary.status)
            )
        }

        var output = primary.stdout
        let kind = WhoisQueryClassifier.classify(query)
        if server == nil,
           kind == .domain,
           Self.needsDomainFallback(output) {
            let fallback = try? await runner.run(
                executable: "/usr/bin/whois",
                arguments: ["-i", "domain", query]
            )
            if let fallback,
               fallback.status == 0,
               Self.hasUsefulDomainRecord(fallback.stdout) {
                output = Self.trimFallbackPreamble(fallback.stdout)
            }
        }

        let raw = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else {
            throw ProbeError.message(L10n.t("WHOIS 服务器未返回内容。", "The WHOIS server returned no content."))
        }
        return WhoisParser.parse(
            query: query,
            output: raw,
            queriedServer: server
        )
    }

    private static func normalizedQuery(_ input: String) throws -> String {
        var query = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            !query.isEmpty,
            !query.hasPrefix("-"),
            !query.contains(where: \.isWhitespace),
            !query.contains(where: { "/?#@\"\\".contains($0) })
        else {
            throw ProbeError.message(L10n.t("请输入有效的域名、IP 地址或 ASN。", "Enter a valid domain, IP address or ASN."))
        }

        let kind = WhoisQueryClassifier.classify(query)
        switch kind {
        case .domain:
            while query.hasSuffix(".") {
                query.removeLast()
            }
            query = query.lowercased()
        case .asn:
            query = query.uppercased()
        case .ipv4, .ipv6, .unknown:
            break
        }
        guard !query.isEmpty else {
            throw ProbeError.message(L10n.t("请输入有效的域名、IP 地址或 ASN。", "Enter a valid domain, IP address or ASN."))
        }
        return query
    }

    private static func normalizedServer(_ input: String) throws -> String? {
        let server = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !server.isEmpty else {
            return nil
        }
        guard
            !server.hasPrefix("-"),
            !server.contains(where: \.isWhitespace),
            !server.contains(where: { "/?#@\"\\".contains($0) })
        else {
            throw ProbeError.message(L10n.t("自定义 WHOIS 服务器主机名无效。", "Invalid custom WHOIS server hostname."))
        }
        return server
    }

    private static func needsDomainFallback(_ output: String) -> Bool {
        let lower = output.lowercased()
        guard !lower.contains("registrar:"),
              !lower.contains("domain name:") else {
            return false
        }
        return lower.contains("source:       iana")
            || lower.contains("source: iana")
            || lower.contains("% iana whois server")
    }

    private static func hasUsefulDomainRecord(_ output: String) -> Bool {
        let lower = output.lowercased()
        return lower.contains("domain name:")
            && (lower.contains("registrar:") || lower.contains("registry expiry"))
    }

    private static func trimFallbackPreamble(_ output: String) -> String {
        let lines = output.components(separatedBy: .newlines)
        guard let index = lines.firstIndex(where: {
            let line = $0.trimmingCharacters(in: .whitespaces).lowercased()
            return line.hasPrefix("domain name:")
                || line.hasPrefix("registrar:")
                || line.hasPrefix("registry expiry")
        }) else {
            return output
        }
        return lines[index...].joined(separator: "\n")
    }

    private static func errorMessage(_ stderr: String, status: Int32) -> String {
        let detail = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        if detail.isEmpty {
            return L10n.t("WHOIS 查询失败（退出码 \(status)）。", "WHOIS lookup failed (exit \(status)).")
        }
        return detail
    }
}

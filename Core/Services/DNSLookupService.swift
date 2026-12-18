import Foundation

public enum DigOutputParser {
    public static func parse(_ output: String) -> [DNSRecord] {
        var records: [DNSRecord] = []
        var seen = Set<String>()

        for rawLine in output.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix(";") else {
                continue
            }
            let parts = line.split(whereSeparator: \.isWhitespace)
            guard
                parts.count >= 5,
                let ttl = Int(parts[1]),
                let type = DNSRecordType(rawValue: String(parts[3]).uppercased())
            else {
                continue
            }

            let name = canonicalName(String(parts[0]))
            let rawValue = parts[4...].joined(separator: " ")
            let value: String
            switch type {
            case .a, .aaaa:
                value = rawValue
            case .cname, .ns:
                value = canonicalName(rawValue)
            case .mx:
                let mxParts = rawValue.split(whereSeparator: \.isWhitespace)
                if mxParts.count == 2 {
                    value = "\(mxParts[0]) \(canonicalName(String(mxParts[1])))"
                } else {
                    value = rawValue
                }
            case .txt:
                value = rawValue
                    .replacingOccurrences(of: "\" \"", with: "")
                    .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            }

            let record = DNSRecord(name: name, type: type, ttl: ttl, value: value)
            if seen.insert(record.id).inserted {
                records.append(record)
            }
        }
        return records.sorted {
            if $0.type.rawValue != $1.type.rawValue {
                return $0.type.rawValue < $1.type.rawValue
            }
            return $0.value.localizedCaseInsensitiveCompare($1.value) == .orderedAscending
        }
    }

    public static func canonicalName(_ input: String) -> String {
        var value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        while value.hasSuffix(".") {
            value.removeLast()
        }
        return value.lowercased()
    }
}

public struct DNSLookupService: Sendable {
    private let runner: CommandRunner

    public init(runner: CommandRunner = CommandRunner()) {
        self.runner = runner
    }

    public func lookup(
        domain input: String,
        mode: DNSLookupMode,
        caseSeed: UInt64 = UInt64.random(in: 1...UInt64.max)
    ) async throws -> DNSLookupResult {
        let started = DispatchTime.now().uptimeNanoseconds
        let domain = try Self.normalizedDomain(input)
        var records: [DNSRecord] = []
        var servers: [String] = []

        switch mode {
        case .normal:
            for type in DNSRecordType.allCases {
                let output = try await dig([
                    "+time=2",
                    "+tries=1",
                    "+noall",
                    "+answer",
                    domain,
                    type.rawValue
                ])
                records.append(contentsOf: DigOutputParser.parse(output))
            }
        case .authoritative:
            servers = try await authoritativeAddresses(for: domain)
            let queryName = Self.mixedCaseName(domain, seed: caseSeed)
            for type in DNSRecordType.allCases {
                for server in servers {
                    let output = try await dig([
                        "@\(server)",
                        "+norecurse",
                        "+time=2",
                        "+tries=1",
                        "+noall",
                        "+answer",
                        queryName,
                        type.rawValue
                    ])
                    records.append(contentsOf: DigOutputParser.parse(output))
                }
            }
        }

        let unique = Dictionary(grouping: records, by: \.id)
            .compactMap { $0.value.first }
            .sorted {
                if $0.type.rawValue != $1.type.rawValue {
                    return $0.type.rawValue < $1.type.rawValue
                }
                return $0.value.localizedCaseInsensitiveCompare($1.value) == .orderedAscending
            }
        let elapsed = Double(
            DispatchTime.now().uptimeNanoseconds - started
        ) / 1_000_000
        return DNSLookupResult(
            domain: domain,
            mode: mode,
            records: unique,
            servers: servers,
            durationMilliseconds: elapsed
        )
    }

    public func observe(
        domain: String,
        mode: DNSLookupMode,
        durationSeconds: TimeInterval,
        intervalSeconds: TimeInterval = 5
    ) -> AsyncThrowingStream<DNSWatchSample, Error> {
        AsyncThrowingStream { continuation in
            let worker = Task {
                let deadline = Date().addingTimeInterval(durationSeconds)
                var iteration = 0
                let baseSeed = UInt64.random(in: 1...UInt64.max)

                while !Task.isCancelled {
                    do {
                        let result = try await lookup(
                            domain: domain,
                            mode: mode,
                            caseSeed: baseSeed &+ UInt64(iteration * 7919)
                        )
                        continuation.yield(
                            DNSWatchSample(iteration: iteration + 1, result: result)
                        )
                    } catch is CancellationError {
                        return
                    } catch {
                        continuation.finish(throwing: error)
                        return
                    }

                    iteration += 1
                    let remaining = deadline.timeIntervalSinceNow
                    if remaining <= 0 {
                        break
                    }
                    let delay = min(max(intervalSeconds, 0.1), remaining)
                    do {
                        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    } catch {
                        break
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { @Sendable _ in
                worker.cancel()
            }
        }
    }

    public static func mixedCaseName(_ domain: String, seed: UInt64) -> String {
        var state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
        var output = ""
        for scalar in domain.lowercased().unicodeScalars {
            if scalar.value >= 97, scalar.value <= 122 {
                state = state &* 6364136223846793005 &+ 1442695040888963407
                if (state >> 63) == 1 {
                    output.append(Character(UnicodeScalar(scalar.value - 32)!))
                } else {
                    output.append(Character(scalar))
                }
            } else {
                output.append(Character(scalar))
            }
        }
        return output
    }

    private func authoritativeAddresses(
        for domain: String
    ) async throws -> [String] {
        let labels = domain.split(separator: ".").map(String.init)
        guard labels.count >= 2 else {
            throw ProbeError.message(
                L10n.t("无法为“\(domain)”发现权威 DNS 服务器。", "Could not discover authoritative DNS servers for “\(domain)”.")
            )
        }

        var nameservers: [String] = []
        for index in 0..<(labels.count - 1) {
            let candidate = labels[index...].joined(separator: ".")
            let output = try await dig(["+short", candidate, "NS"])
            nameservers = shortValues(output)
            if !nameservers.isEmpty {
                break
            }
        }
        guard !nameservers.isEmpty else {
            throw ProbeError.message(
                L10n.t("未找到该域名的权威 NS，无法排除缓存解析。", "No authoritative NS was found, so cache bypass is unavailable.")
            )
        }

        var addresses: [String] = []
        var seen = Set<String>()
        for nameserver in nameservers.prefix(4) {
            for type in ["A", "AAAA"] {
                let output = try? await dig(["+short", nameserver, type])
                for address in shortValues(output ?? "") where IPAddressClassifier.isValid(address) {
                    if seen.insert(address).inserted {
                        addresses.append(address)
                    }
                }
            }
        }
        guard !addresses.isEmpty else {
            throw ProbeError.message(
                L10n.t("无法解析权威 NS 的地址。", "Could not resolve authoritative nameserver addresses.")
            )
        }
        return addresses
    }

    private func dig(_ arguments: [String]) async throws -> String {
        let result = try await runner.run(
            executable: "/usr/bin/dig",
            arguments: arguments
        )
        if result.status != 0,
           result.stdout.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let detail = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            throw ProbeError.message(
                detail.isEmpty
                    ? L10n.t("DNS 查询失败。", "DNS lookup failed.")
                    : detail
            )
        }
        return result.stdout
    }

    private func shortValues(_ output: String) -> [String] {
        output.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix(";") }
    }

    private static func normalizedDomain(_ input: String) throws -> String {
        var domain = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard
            !domain.isEmpty,
            !domain.hasPrefix("-"),
            !domain.contains(where: \.isWhitespace),
            !domain.contains(where: { "/?#@\"\\".contains($0) })
        else {
            throw ProbeError.message(
                L10n.t("请输入有效的域名，例如 example.com。", "Enter a valid domain, e.g. example.com.")
            )
        }
        while domain.hasSuffix(".") {
            domain.removeLast()
        }
        guard domain.contains("."), !domain.isEmpty else {
            throw ProbeError.message(
                L10n.t("请输入完整域名，例如 example.com。", "Enter a full domain name, e.g. example.com.")
            )
        }
        return domain
    }
}

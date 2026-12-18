import Foundation

public struct PingService: Sendable {
    public let runner: CommandRunner

    public init(runner: CommandRunner) {
        self.runner = runner
    }

    public func run(
        host: String,
        count: Int,
        interval: Double
    ) async throws -> PingResult {
        let result = try await runner.run(
            executable: "/sbin/ping",
            arguments: [
                "-n",
                "-c", "\(count)",
                "-i", String(format: "%.1f", interval),
                "-W", "1000",
                host
            ]
        )
        let parsed = PingParser.parse(result.stdout + "\n" + result.stderr)
        guard parsed.summary != nil || !parsed.samples.isEmpty else {
            let detail = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            throw ProbeError.message(
                detail.isEmpty ? L10n.t("Ping 未返回可解析结果。", "Ping returned no parseable result.") : detail
            )
        }
        return parsed
    }
}

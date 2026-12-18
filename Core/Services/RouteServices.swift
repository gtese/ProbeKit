import Foundation

public struct TracerouteService: Sendable {
    public let runner: CommandRunner

    public init(runner: CommandRunner) {
        self.runner = runner
    }

    public func run(host: String) async throws -> [RouteHop] {
        let result = try await runner.run(
            executable: "/usr/sbin/traceroute",
            arguments: ["-n", "-m", "20", "-q", "1", "-w", "1", host]
        )
        let hops = TracerouteParser.parse(result.stdout)
        guard !hops.isEmpty else {
            let detail = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            throw ProbeError.message(
                detail.isEmpty ? L10n.t("Traceroute 未返回路由节点。", "Traceroute returned no hops.") : detail
            )
        }
        return hops
    }
}

public struct DefaultRouteService: Sendable {
    public let runner: CommandRunner

    public init(runner: CommandRunner) {
        self.runner = runner
    }

    public func current() async throws -> DefaultRoute? {
        let result = try await runner.run(
            executable: "/sbin/route",
            arguments: ["-n", "get", "default"]
        )
        return DefaultRouteParser.parse(result.stdout)
    }
}

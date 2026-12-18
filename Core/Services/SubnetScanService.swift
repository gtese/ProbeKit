import Foundation

public struct SubnetScanService: Sendable {
    public init() {}

    public func stream(
        request: SubnetScanRequest
    ) -> AsyncThrowingStream<SubnetScanResult, Error> {
        guard !request.targets.isEmpty else {
            return AsyncThrowingStream { continuation in
                continuation.finish()
            }
        }

        return AsyncThrowingStream { continuation in
            let worker = Task {
                await withTaskGroup(of: SubnetScanResult.self) { group in
                    var iterator = request.targets.makeIterator()
                    let initialCount = min(32, request.targets.count)

                    for _ in 0..<initialCount {
                        if let target = iterator.next() {
                            addTask(
                                to: &group,
                                target: target,
                                request: request
                            )
                        }
                    }

                    while let result = await group.next() {
                        if Task.isCancelled {
                            group.cancelAll()
                            break
                        }
                        continuation.yield(result)
                        if let target = iterator.next() {
                            addTask(
                                to: &group,
                                target: target,
                                request: request
                            )
                        }
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { @Sendable _ in
                worker.cancel()
            }
        }
    }

    private func addTask(
        to group: inout TaskGroup<SubnetScanResult>,
        target: String,
        request: SubnetScanRequest
    ) {
        group.addTask {
            switch request.mode {
            case .alive:
                await Self.probeAlive(target)
            case .ports:
                await Self.probePorts(
                    target,
                    ports: request.ports,
                    timeoutSeconds: request.timeoutSeconds
                )
            }
        }
    }

    private static func probeAlive(_ target: String) async -> SubnetScanResult {
        var latency: Double?
        let events = PingStreamService().stream(
            host: target,
            count: 1,
            interval: 1.0
        )

        do {
            for try await event in events {
                try Task.checkCancellation()
                switch event {
                case let .sample(sample):
                    latency = sample.milliseconds
                    return SubnetScanResult(
                        address: target,
                        detected: true,
                        openPorts: [],
                        latencyMilliseconds: latency,
                        detail: L10n.t("ICMP 响应", "ICMP reply")
                    )
                case .failed:
                    break
                case .timeout, .completed:
                    continue
                }
            }
        } catch {
            // No ICMP response is shown as not detected.
        }

        return SubnetScanResult(
            address: target,
            detected: false,
            openPorts: [],
            latencyMilliseconds: nil,
            detail: L10n.t("未收到 ICMP 响应", "No ICMP reply")
        )
    }

    private static func probePorts(
        _ target: String,
        ports: [UInt16],
        timeoutSeconds: Double
    ) async -> SubnetScanResult {
        guard !ports.isEmpty else {
            return SubnetScanResult(
                address: target,
                detected: false,
                openPorts: [],
                latencyMilliseconds: nil,
                detail: L10n.t("未指定端口", "No port specified")
            )
        }

        let results = await SocketProbeService(
            timeoutSeconds: timeoutSeconds
        ).probe(
            host: target,
            ports: ports,
            transport: .tcp,
            maxConcurrency: min(max(ports.count, 1), 4)
        )
        let open = results.filter {
            $0.outcome == TCPProbeOutcome.open.title
        }
        let openPorts = open.map(\.port).sorted()
        let latencies = open.compactMap(\.latencyMilliseconds)

        return SubnetScanResult(
            address: target,
            detected: !openPorts.isEmpty,
            openPorts: openPorts,
            latencyMilliseconds: latencies.min(),
            detail: openPorts.isEmpty
                ? L10n.t("未检测到开放端口", "No open ports detected")
                : L10n.t("开放端口 ", "Open ports ") + openPorts.map(String.init).joined(separator: ", ")
        )
    }
}

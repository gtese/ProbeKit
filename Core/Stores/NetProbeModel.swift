import Foundation
import Observation

@MainActor
@Observable
public final class NetProbeModel {
    public var selectedTool: DiagnosticTool = .ping
    public var targetHost = "1.1.1.1"
    public var pingCount = 4
    public var pingInterval = 1.0
    public var portMode: PortScanMode = .common
    public var portSpec = "22,80,443"
    public var transport: TransportProtocol = .tcp

    public private(set) var isRunning = false
    public private(set) var activeTool: DiagnosticTool?
    public private(set) var interactionError: String?

    public private(set) var pingResult: PingResult?
    public private(set) var pingError: String?

    public private(set) var portResults: [PortProbeResult] = []
    public private(set) var portProgress = 0
    public private(set) var portTargetCount = 0
    public private(set) var lastPortMode: PortScanMode?
    public private(set) var lastPortHost: String?
    public private(set) var portError: String?

    public private(set) var routeHops: [RouteHop] = []
    public private(set) var defaultRoute: DefaultRoute?
    public private(set) var routeError: String?

    public private(set) var interfaces: [NetworkInterfaceInfo] = []
    public private(set) var interfaceError: String?

    @ObservationIgnored private let client: DiagnosticsClient
    @ObservationIgnored private var runTask: Task<Void, Never>?

    public init(client: DiagnosticsClient = .live) {
        self.client = client
    }

    public func startSelected() {
        runTask?.cancel()
        runTask = Task { [weak self] in
            await self?.runSelected()
        }
    }

    public func cancel() {
        runTask?.cancel()
        runTask = nil
    }

    public func runSelected() async {
        guard !isRunning else {
            return
        }

        let tool = selectedTool
        interactionError = nil

        if tool != .interfaces {
            guard let host = normalizedHost else {
                interactionError = "请输入有效的主机名或 IP 地址，且不能以“-”开头。"
                return
            }
            guard tool != .ports else {
                await runPorts(host: host)
                return
            }
            await runHostTool(tool, host: host)
            return
        }

        await loadInterfaces()
    }

    private var normalizedHost: String? {
        let host = targetHost.trimmingCharacters(in: .whitespacesAndNewlines)
        guard
            !host.isEmpty,
            !host.hasPrefix("-"),
            !host.contains(where: \.isWhitespace)
        else {
            return nil
        }
        return host
    }

    private func runHostTool(
        _ tool: DiagnosticTool,
        host: String
    ) async {
        isRunning = true
        activeTool = tool
        defer {
            isRunning = false
            activeTool = nil
        }

        do {
            switch tool {
            case .ping:
                pingError = nil
                pingResult = nil
                pingResult = try await client.ping(
                    host,
                    min(max(pingCount, 1), 20),
                    pingInterval
                )
            case .route:
                routeError = nil
                routingStateClear()
                let snapshot = try await client.route(host)
                routeHops = snapshot.hops
                defaultRoute = snapshot.defaultRoute
            default:
                break
            }
        } catch is CancellationError {
            return
        } catch {
            if tool == .ping {
                pingError = error.localizedDescription
            } else {
                routeError = error.localizedDescription
            }
        }
    }

    private func runPorts(host: String) async {
        let requestedMode = portMode
        let plan: PortScanPlan
        switch PortCatalog.plan(
            for: requestedMode,
            customSpec: portSpec,
            transport: transport
        ) {
        case let .success(value):
            plan = value
        case let .failure(error):
            interactionError = error.description
            return
        }

        isRunning = true
        activeTool = .ports
        portError = nil
        portResults = []
        portProgress = 0
        portTargetCount = plan.ports.count
        lastPortMode = requestedMode
        lastPortHost = host
        defer {
            isRunning = false
            activeTool = nil
        }

        do {
            let results = client.portStream(
                host,
                plan.ports,
                transport,
                plan.timeoutSeconds,
                plan.maxConcurrency
            )
            for try await result in results {
                try Task.checkCancellation()
                portProgress += 1
                guard !plan.onlyDetected || result.isDetected else {
                    continue
                }
                portResults.append(result)
                portResults.sort { $0.port < $1.port }
            }
        } catch is CancellationError {
            return
        } catch {
            portError = error.localizedDescription
        }
    }

    private func loadInterfaces() async {
        isRunning = true
        activeTool = .interfaces
        interfaceError = nil
        defer {
            isRunning = false
            activeTool = nil
        }

        interfaces = await client.interfaces()
    }

    private func routingStateClear() {
        routeHops = []
        defaultRoute = nil
    }
}

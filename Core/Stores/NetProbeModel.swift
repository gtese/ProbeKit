import Foundation
import Observation

public enum PortActivity: Equatable, Sendable {
    case scan
    case serviceAuth
}

@MainActor
@Observable
public final class NetProbeModel {
    public var selectedTool: DiagnosticTool = .ping
    public var targetHost = "1.1.1.1"
    public var pingTargetsInput = "1.1.1.1"
    public var pingCount = 100
    public var pingLimitEnabled = false
    public var pingInterval = 1.0
    public var selectedPingTarget: String?
    public var portMode: PortScanMode = .common
    public var portSpec = "22,80,443"
    public var transport: TransportProtocol = .tcp
    public var serviceAuthService: AuthenticatedService = .smtp
    public var serviceAuthPort = Int(AuthenticatedService.smtp.defaultPort)
    public var serviceAuthSecurity: ServiceSecurityPolicy = .automatic
    public var serviceAuthUsername = ""
    public var serviceAuthPassword = ""
    public var serviceAuthClearsPassword = true
    public var serviceAuthOptions = ServiceAuthOptions()
    public var whoisServer = ""
    public var subnetInput = "192.168.1.0/24"
    public var subnetMode: SubnetScanMode = .alive
    public var subnetPortSpec = "80"

    public private(set) var isRunning = false
    public private(set) var activeTool: DiagnosticTool?
    public private(set) var portActivity: PortActivity?
    public private(set) var interactionError: String?

    public private(set) var pingRuns: [PingTargetState] = []
    public private(set) var pingError: String?

    public private(set) var portResults: [PortProbeResult] = []
    public private(set) var portProgress = 0
    public private(set) var portTargetCount = 0
    public private(set) var lastPortMode: PortScanMode?
    public private(set) var lastPortHost: String?
    public private(set) var portError: String?
    public private(set) var serviceAuthResult: ServiceAuthResult?
    public private(set) var serviceAuthError: String?

    public private(set) var whoisRecord: WhoisRecord?
    public private(set) var whoisError: String?

    public private(set) var subnetTargets: [SubnetTargetState] = []
    public private(set) var subnetProgress = 0
    public private(set) var subnetTargetCount = 0
    public private(set) var lastSubnetMode: SubnetScanMode?
    public private(set) var lastSubnetPorts: [UInt16] = []
    public private(set) var subnetError: String?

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

    public var pingResult: PingResult? {
        pingRuns.first?.result
    }

    public func startSelected() {
        runTask?.cancel()
        runTask = Task { [weak self] in
            await self?.runSelected()
        }
    }

    public func startServiceAuth() {
        runTask?.cancel()
        runTask = Task { [weak self] in
            await self?.runServiceAuth()
        }
    }

    public func cancel() {
        runTask?.cancel()
        runTask = nil
    }

    public func selectAuthenticatedService(_ service: AuthenticatedService) {
        serviceAuthService = service
        serviceAuthPort = Int(service.defaultPort)
        serviceAuthSecurity = .automatic
        serviceAuthPassword = ""
        serviceAuthOptions = ServiceAuthOptions()
        serviceAuthResult = nil
        serviceAuthError = nil
    }

    public func clearServiceAuthPassword() {
        serviceAuthPassword = ""
    }

    public func runSelected() async {
        guard !isRunning else {
            return
        }

        let tool = selectedTool
        interactionError = nil

        if tool == .ping {
            await runPingBatch()
            return
        }
        if tool == .serviceAuth {
            await runServiceAuth()
            return
        }
        if tool == .subnet {
            await runSubnetScan()
            return
        }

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

    private func runPingBatch() async {
        let hosts: [String]
        switch PingTargetParser.parse(pingTargetsInput) {
        case let .success(values):
            hosts = values
        case let .failure(error):
            interactionError = error.localizedDescription
            return
        }

        let count: Int? = pingLimitEnabled
            ? min(max(pingCount, 1), 1_000)
            : nil
        let interval = pingInterval
        if let count {
            pingCount = count
        }
        pingError = nil
        pingRuns = hosts.map {
            PingTargetState(host: $0, targetCount: count)
        }
        selectedPingTarget = hosts.first
        isRunning = true
        activeTool = .ping
        defer {
            isRunning = false
            activeTool = nil
        }

        await withTaskGroup(of: Void.self) { group in
            for host in hosts {
                group.addTask { [weak self] in
                    await self?.runPingTarget(
                        host,
                        count: count,
                        interval: interval
                    )
                }
            }
            await group.waitForAll()
        }
    }

    private func runPingTarget(
        _ host: String,
        count: Int?,
        interval: Double
    ) async {
        guard let index = pingRuns.firstIndex(where: { $0.host == host }) else {
            return
        }
        pingRuns[index].status = .running

        do {
            let events = client.pingStream(host, count, interval)
            for try await event in events {
                try Task.checkCancellation()
                applyPingEvent(event, host: host)
            }
            if Task.isCancelled {
                markPingCancelled(host)
                return
            }
            if let finalIndex = pingRuns.firstIndex(where: { $0.host == host }),
               pingRuns[finalIndex].status == .running {
                pingRuns[finalIndex].status = .failed
                pingRuns[finalIndex].errorMessage = "Ping 进程意外结束。"
            }
        } catch is CancellationError {
            markPingCancelled(host)
        } catch {
            if let finalIndex = pingRuns.firstIndex(where: { $0.host == host }) {
                pingRuns[finalIndex].status = .failed
                pingRuns[finalIndex].errorMessage = error.localizedDescription
            }
        }
    }

    private func applyPingEvent(_ event: PingStreamEvent, host: String) {
        guard let index = pingRuns.firstIndex(where: { $0.host == host }) else {
            return
        }

        switch event {
        case let .sample(sample):
            pingRuns[index].samples.append(sample)
            pingRuns[index].samples.sort { $0.sequence < $1.sequence }
            pingRuns[index].progress = max(
                pingRuns[index].progress,
                sample.sequence + 1
            )
        case let .timeout(sequence):
            if !pingRuns[index].timedOutSequences.contains(sequence) {
                pingRuns[index].timedOutSequences.append(sequence)
                pingRuns[index].timedOutSequences.sort()
            }
            pingRuns[index].progress = max(
                pingRuns[index].progress,
                sequence + 1
            )
        case let .completed(result):
            pingRuns[index].samples = result.samples
            pingRuns[index].summary = result.summary
            pingRuns[index].progress = max(
                pingRuns[index].progress,
                result.summary?.transmitted
                    ?? (result.samples.count + pingRuns[index].timedOutSequences.count)
            )
            pingRuns[index].status = .completed
        case let .failed(message):
            pingRuns[index].status = .failed
            pingRuns[index].errorMessage = message
        }
    }

    private func markPingCancelled(_ host: String) {
        guard let index = pingRuns.firstIndex(where: { $0.host == host }),
              pingRuns[index].status == .running
                || pingRuns[index].status == .queued else {
            return
        }
        pingRuns[index].status = .cancelled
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
            case .whois:
                whoisError = nil
                whoisRecord = nil
                whoisRecord = try await client.whois(host, whoisServer)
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
            switch tool {
            case .whois:
                whoisError = error.localizedDescription
            case .route:
                routeError = error.localizedDescription
            default:
                break
            }
        }
    }

    private func runSubnetScan() async {
        let targets: [String]
        switch SubnetTargetParser.parse(subnetInput) {
        case let .success(values):
            targets = values
        case let .failure(error):
            subnetError = error.localizedDescription
            return
        }

        let mode = subnetMode
        let ports: [UInt16]
        switch mode {
        case .alive:
            ports = []
        case .ports:
            switch PortSpecParser.parse(subnetPortSpec) {
            case let .success(values):
                guard values.count <= SubnetTargetParser.maximumPorts else {
                    subnetError = "网段端口扫描单次最多支持 \(SubnetTargetParser.maximumPorts) 个端口。"
                    return
                }
                ports = values
            case let .failure(error):
                subnetError = error.description
                return
            }
        }

        subnetError = nil
        subnetTargets = targets.map { SubnetTargetState(address: $0) }
        subnetProgress = 0
        subnetTargetCount = targets.count
        lastSubnetMode = mode
        lastSubnetPorts = ports
        isRunning = true
        activeTool = .subnet
        defer {
            isRunning = false
            activeTool = nil
            markUnfinishedSubnetTargetsCancelled()
        }

        let request = SubnetScanRequest(
            targets: targets,
            mode: mode,
            ports: ports,
            timeoutSeconds: mode == .alive ? 1.0 : 0.6
        )

        do {
            for try await result in client.subnetScan(request) {
                try Task.checkCancellation()
                applySubnetResult(result)
                subnetProgress += 1
            }
        } catch is CancellationError {
            return
        } catch {
            subnetError = error.localizedDescription
        }
    }

    private func applySubnetResult(_ result: SubnetScanResult) {
        guard let index = subnetTargets.firstIndex(where: {
            $0.address == result.address
        }) else {
            return
        }
        subnetTargets[index].status = result.detected
            ? .detected
            : .notDetected
        subnetTargets[index].openPorts = result.openPorts
        subnetTargets[index].latencyMilliseconds = result.latencyMilliseconds
        subnetTargets[index].detail = result.detail
    }

    private func markUnfinishedSubnetTargetsCancelled() {
        guard subnetProgress < subnetTargetCount else {
            return
        }
        for index in subnetTargets.indices {
            if subnetTargets[index].status == .pending
                || subnetTargets[index].status == .scanning {
                subnetTargets[index].status = .cancelled
                subnetTargets[index].detail = "已取消"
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
        portActivity = .scan
        portError = nil
        portResults = []
        portProgress = 0
        portTargetCount = plan.ports.count
        lastPortMode = requestedMode
        lastPortHost = host
        defer {
            isRunning = false
            activeTool = nil
            portActivity = nil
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

    public func runServiceAuth() async {
        guard !isRunning else {
            return
        }
        guard let host = normalizedHost else {
            serviceAuthError = "请输入有效的主机名或 IP 地址，且不能以“-”开头。"
            return
        }
        guard (1...65_535).contains(serviceAuthPort) else {
            serviceAuthError = "端口必须在 1–65535 之间。"
            return
        }
        guard !serviceAuthUsername.isEmpty else {
            serviceAuthError = "请输入用户名或 Bind DN。"
            return
        }
        guard !serviceAuthPassword.isEmpty else {
            serviceAuthError = "请输入密码。"
            return
        }

        isRunning = true
        activeTool = .serviceAuth
        serviceAuthError = nil
        serviceAuthResult = nil
        defer {
            isRunning = false
            activeTool = nil
            if serviceAuthClearsPassword {
                serviceAuthPassword = ""
            }
        }

        do {
            serviceAuthResult = try await client.serviceAuth(
                ServiceAuthRequest(
                    host: host,
                    port: UInt16(serviceAuthPort),
                    service: serviceAuthService,
                    security: serviceAuthSecurity,
                    username: serviceAuthUsername,
                    password: serviceAuthPassword,
                    options: serviceAuthOptions
                )
            )
        } catch is CancellationError {
            return
        } catch {
            serviceAuthError = error.localizedDescription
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

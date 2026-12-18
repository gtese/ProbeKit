import Foundation
import Observation

public enum PortActivity: Equatable, Sendable {
    case scan
    case serviceAuth
}

@MainActor
@Observable
public final class ProbeKitModel {
    public var language: AppLanguage = L10n.language
    public var selectedTool: DiagnosticTool = .ping
    public var targetHost = "example.com"
    public var pingTargetsInput = "example.com"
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
    public var dnsMode: DNSLookupMode = .normal
    public var dnsWatchEnabled = false
    public var dnsWatchDuration: DNSWatchDuration = .minutes5
    public var bandwidthMode: BandwidthMode = .server
    public var bandwidthDirection: BandwidthDirection = .upload
    public var bandwidthPort = 5_201
    public var bandwidthDuration = 10.0
    public var bandwidthStreams = 4
    public var networkCalculatorIP = "192.168.1.10"
    public var networkCalculatorMask = "255.255.255.0"
    public var networkCalculatorDesiredHosts = 254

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

    public private(set) var dnsResult: DNSLookupResult?
    public private(set) var dnsObservations: [DNSObservation] = []
    public private(set) var dnsError: String?

    public private(set) var publicIPResult: PublicIPResult?
    public private(set) var publicIPError: String?

    public private(set) var geoIPResult: GeoIPResult?
    public private(set) var geoIPError: String?

    public private(set) var bandwidthListeningPort: UInt16?
    public private(set) var bandwidthTotalBytes: Int64 = 0
    public private(set) var bandwidthInstantMbps = 0.0
    public private(set) var bandwidthResults: [BandwidthResult] = []
    public private(set) var bandwidthError: String?

    public private(set) var networkCalculation: IPv4SubnetCalculation?
    public private(set) var networkDesign: IPv4MaskDesign?
    public private(set) var networkCalculatorError: String?

    public private(set) var routeHops: [RouteHop] = []
    public private(set) var defaultRoute: DefaultRoute?
    public private(set) var routeError: String?

    public private(set) var interfaces: [NetworkInterfaceInfo] = []
    public private(set) var interfaceError: String?

    @ObservationIgnored private let client: DiagnosticsClient
    @ObservationIgnored private var runTask: Task<Void, Never>?
    @ObservationIgnored private var bandwidthSnapshots: [Int: BandwidthSnapshot] = [:]

    public init(client: DiagnosticsClient = .live) {
        self.client = client
    }

    public var pingResult: PingResult? {
        pingRuns.first?.result
    }

    public var bandwidthActiveStreamCount: Int {
        bandwidthSnapshots.count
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
        if tool == .dns {
            await runDNSLookup()
            return
        }
        if tool == .geoIP {
            await runGeoIPLookup()
            return
        }
        if tool == .bandwidth {
            await runBandwidthTest()
            return
        }
        if tool == .networkCalculator {
            calculateNetworkMask()
            return
        }

        if tool != .interfaces {
            guard let host = normalizedHost else {
                interactionError = L10n.t(
                    "请输入有效的主机名或 IP 地址，且不能以“-”开头。",
                    "Enter a valid hostname or IP address that does not start with “-”."
                )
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
                pingRuns[finalIndex].errorMessage = L10n.t("Ping 进程意外结束。", "Ping ended unexpectedly.")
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
                    subnetError = L10n.t(
                        "网段端口扫描单次最多支持 \(SubnetTargetParser.maximumPorts) 个端口。",
                        "Subnet port scans support at most \(SubnetTargetParser.maximumPorts) ports."
                    )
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
                subnetTargets[index].detail = L10n.t("已取消", "Cancelled")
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
            serviceAuthError = L10n.t(
                "请输入有效的主机名或 IP 地址，且不能以“-”开头。",
                "Enter a valid hostname or IP address that does not start with “-”."
            )
            return
        }
        guard (1...65_535).contains(serviceAuthPort) else {
            serviceAuthError = L10n.t("端口必须在 1–65535 之间。", "Port must be between 1 and 65535.")
            return
        }
        guard !serviceAuthUsername.isEmpty else {
            serviceAuthError = L10n.t("请输入用户名或 Bind DN。", "Enter a username or Bind DN.")
            return
        }
        guard !serviceAuthPassword.isEmpty else {
            serviceAuthError = L10n.t("请输入密码。", "Enter a password.")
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
        publicIPError = nil
        publicIPResult = nil
        defer {
            isRunning = false
            activeTool = nil
        }

        let ipTask = Task {
            try? await client.publicIP()
        }
        interfaces = await client.interfaces()
        if let result = await ipTask.value {
            publicIPResult = result
        } else {
            publicIPError = L10n.t(
                "无法获取公网 IP，请检查网络连接或稍后重试。",
                "Unable to get public IP. Check your connection and try again."
            )
        }
    }

    private func runDNSLookup() async {
        guard let domain = normalizedHost else {
            dnsError = L10n.t(
                "请输入有效的域名，例如 example.com。",
                "Enter a valid domain, e.g. example.com."
            )
            return
        }

        let mode: DNSLookupMode = dnsWatchEnabled ? .authoritative : dnsMode
        dnsError = nil
        dnsResult = nil
        dnsObservations = []
        isRunning = true
        activeTool = .dns
        defer {
            isRunning = false
            activeTool = nil
        }

        do {
            if dnsWatchEnabled {
                var previousSignature: Set<String>?
                for try await sample in client.dnsObserve(
                    domain,
                    mode,
                    dnsWatchDuration.rawValue,
                    5
                ) {
                    try Task.checkCancellation()
                    let signature = Set(sample.result.records.map {
                        "\($0.type.rawValue)|\($0.value.lowercased())"
                    })
                    let changed = previousSignature != nil
                        && previousSignature != signature
                    dnsResult = sample.result
                    dnsObservations.append(
                        DNSObservation(
                            index: sample.iteration,
                            timestamp: sample.result.queriedAt,
                            records: sample.result.records,
                            servers: sample.result.servers,
                            durationMilliseconds: sample.result.durationMilliseconds,
                            changed: changed
                        )
                    )
                    previousSignature = signature
                }
            } else {
                let result = try await client.dnsLookup(domain, mode)
                dnsResult = result
                dnsObservations = [
                    DNSObservation(
                        index: 1,
                        timestamp: result.queriedAt,
                        records: result.records,
                        servers: result.servers,
                        durationMilliseconds: result.durationMilliseconds,
                        changed: false
                    )
                ]
            }
        } catch is CancellationError {
            return
        } catch {
            dnsError = error.localizedDescription
        }
    }

    private func runGeoIPLookup() async {
        let input = targetHost.trimmingCharacters(in: .whitespacesAndNewlines)
        geoIPError = nil
        geoIPResult = nil
        isRunning = true
        activeTool = .geoIP
        defer {
            isRunning = false
            activeTool = nil
        }

        do {
            geoIPResult = try await client.geoIP(input)
        } catch is CancellationError {
            return
        } catch {
            geoIPError = error.localizedDescription
        }
    }

    private func runBandwidthTest() async {
        guard (1...65_535).contains(bandwidthPort) else {
            bandwidthError = L10n.t("端口必须在 1–65535 之间。", "Port must be between 1 and 65535.")
            return
        }
        guard (1...8).contains(bandwidthStreams) else {
            bandwidthError = L10n.t("并发流数量必须在 1–8 之间。", "Stream count must be between 1 and 8.")
            return
        }
        let host: String
        switch bandwidthMode {
        case .server:
            host = ""
        case .client:
            guard let normalizedHost else {
                bandwidthError = L10n.t("请输入有效的服务端主机名或 IP。", "Enter a valid server hostname or IP.")
                return
            }
            host = normalizedHost
        }

        let request = BandwidthRequest(
            mode: bandwidthMode,
            direction: bandwidthDirection,
            host: host,
            port: UInt16(bandwidthPort),
            durationSeconds: max(bandwidthDuration, 1),
            streams: bandwidthStreams
        )
        bandwidthError = nil
        bandwidthListeningPort = nil
        bandwidthTotalBytes = 0
        bandwidthInstantMbps = 0
        bandwidthResults = []
        bandwidthSnapshots = [:]
        isRunning = true
        activeTool = .bandwidth
        defer {
            isRunning = false
            activeTool = nil
            bandwidthInstantMbps = 0
        }

        do {
            for try await event in client.bandwidth(request) {
                try Task.checkCancellation()
                applyBandwidthEvent(event)
            }
        } catch is CancellationError {
            return
        } catch {
            bandwidthError = error.localizedDescription
        }
    }

    public func calculateNetworkMask() {
        networkCalculatorError = nil
        switch IPv4SubnetCalculator.calculate(
            ip: networkCalculatorIP,
            mask: networkCalculatorMask
        ) {
        case let .success(result):
            networkCalculation = result
        case let .failure(error):
            networkCalculation = nil
            networkCalculatorError = error.localizedDescription
        }
    }

    public func designNetworkMask() {
        networkCalculatorError = nil
        switch IPv4SubnetCalculator.design(
            ip: networkCalculatorIP,
            desiredHosts: networkCalculatorDesiredHosts
        ) {
        case let .success(result):
            networkDesign = result
            networkCalculation = result.calculation
        case let .failure(error):
            networkDesign = nil
            networkCalculatorError = error.localizedDescription
        }
    }

    private func applyBandwidthEvent(_ event: BandwidthEvent) {
        switch event {
        case let .listening(port):
            bandwidthListeningPort = port
        case let .progress(snapshot):
            let previous = bandwidthSnapshots[snapshot.streamID]?.bytes ?? 0
            if snapshot.bytes > previous {
                bandwidthTotalBytes += snapshot.bytes - previous
            }
            bandwidthSnapshots[snapshot.streamID] = snapshot
            bandwidthInstantMbps = bandwidthSnapshots.values
                .reduce(0) { $0 + $1.megabitsPerSecond }
        case let .completed(result):
            bandwidthResults.insert(result, at: 0)
            if result.mode == .client {
                bandwidthTotalBytes = result.totalBytes
                bandwidthInstantMbps = result.megabitsPerSecond
            }
        }
    }

    private func routingStateClear() {
        routeHops = []
        defaultRoute = nil
    }
}

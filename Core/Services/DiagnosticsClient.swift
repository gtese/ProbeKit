import Foundation

public struct DiagnosticsClient: Sendable {
    public typealias PingAction = @Sendable (String, Int, Double) async throws -> PingResult
    public typealias PingStreamAction = @Sendable (
        String,
        Int?,
        Double
    ) -> AsyncThrowingStream<PingStreamEvent, Error>
    public typealias PortAction = @Sendable (String, [UInt16], TransportProtocol, Double) async throws -> [PortProbeResult]
    public typealias PortStreamAction = @Sendable (
        String,
        [UInt16],
        TransportProtocol,
        Double,
        Int
    ) -> AsyncThrowingStream<PortProbeResult, Error>
    public typealias ServiceAuthAction = @Sendable (ServiceAuthRequest) async throws -> ServiceAuthResult
    public typealias WhoisAction = @Sendable (String, String) async throws -> WhoisRecord
    public typealias SubnetScanAction = @Sendable (
        SubnetScanRequest
    ) -> AsyncThrowingStream<SubnetScanResult, Error>
    public typealias PublicIPAction = @Sendable () async throws -> PublicIPResult
    public typealias DNSLookupAction = @Sendable (
        String,
        DNSLookupMode
    ) async throws -> DNSLookupResult
    public typealias DNSObserveAction = @Sendable (
        String,
        DNSLookupMode,
        TimeInterval,
        TimeInterval
    ) -> AsyncThrowingStream<DNSWatchSample, Error>
    public typealias GeoIPAction = @Sendable (String) async throws -> GeoIPResult
    public typealias BandwidthAction = @Sendable (
        BandwidthRequest
    ) -> AsyncThrowingStream<BandwidthEvent, Error>
    public typealias RouteAction = @Sendable (String) async throws -> RouteSnapshot
    public typealias InterfaceAction = @Sendable () async -> [NetworkInterfaceInfo]

    public let ping: PingAction
    public let pingStream: PingStreamAction
    public let ports: PortAction
    public let portStream: PortStreamAction
    public let serviceAuth: ServiceAuthAction
    public let whois: WhoisAction
    public let subnetScan: SubnetScanAction
    public let publicIP: PublicIPAction
    public let dnsLookup: DNSLookupAction
    public let dnsObserve: DNSObserveAction
    public let geoIP: GeoIPAction
    public let bandwidth: BandwidthAction
    public let route: RouteAction
    public let interfaces: InterfaceAction

    public init(
        ping: @escaping PingAction,
        ports: @escaping PortAction,
        route: @escaping RouteAction,
        interfaces: @escaping InterfaceAction,
        portStream: PortStreamAction? = nil,
        serviceAuth: ServiceAuthAction? = nil,
        pingStream: PingStreamAction? = nil,
        whois: WhoisAction? = nil,
        subnetScan: SubnetScanAction? = nil,
        publicIP: PublicIPAction? = nil,
        dnsLookup: DNSLookupAction? = nil,
        dnsObserve: DNSObserveAction? = nil,
        geoIP: GeoIPAction? = nil,
        bandwidth: BandwidthAction? = nil
    ) {
        self.ping = ping
        self.ports = ports
        self.route = route
        self.interfaces = interfaces
        if let pingStream {
            self.pingStream = pingStream
        } else {
            self.pingStream = { host, count, interval in
                AsyncThrowingStream { continuation in
                    let task = Task {
                        do {
                            let result = try await ping(host, count ?? 1, interval)
                            continuation.yield(.completed(result))
                            continuation.finish()
                        } catch {
                            continuation.finish(throwing: error)
                        }
                    }
                    continuation.onTermination = { @Sendable _ in
                        task.cancel()
                    }
                }
            }
        }
        if let portStream {
            self.portStream = portStream
        } else {
            self.portStream = { host, candidatePorts, transport, timeout, _ in
                AsyncThrowingStream { continuation in
                    let task = Task {
                        do {
                            let results = try await ports(
                                host,
                                candidatePorts,
                                transport,
                                timeout
                            )
                            for result in results {
                                continuation.yield(result)
                            }
                            continuation.finish()
                        } catch {
                            continuation.finish(throwing: error)
                        }
                    }
                    continuation.onTermination = { @Sendable _ in
                        task.cancel()
                    }
                }
            }
        }
        self.serviceAuth = serviceAuth ?? { _ in
            throw ServiceAuthProbeError.message("服务认证检测尚未配置。")
        }
        self.whois = whois ?? { _, _ in
            throw ProbeError.message("WHOIS 服务尚未配置。")
        }
        self.subnetScan = subnetScan ?? { _ in
            AsyncThrowingStream { continuation in
                continuation.finish()
            }
        }
        self.publicIP = publicIP ?? {
            throw ProbeError.message(
                L10n.t("公网 IP 服务尚未配置。", "Public IP service is not configured.")
            )
        }
        self.dnsLookup = dnsLookup ?? { _, _ in
            throw ProbeError.message(
                L10n.t("DNS 服务尚未配置。", "DNS service is not configured.")
            )
        }
        self.dnsObserve = dnsObserve ?? { _, _, _, _ in
            AsyncThrowingStream { continuation in
                continuation.finish()
            }
        }
        self.geoIP = geoIP ?? { _ in
            throw ProbeError.message(
                L10n.t("归属地服务尚未配置。", "Geolocation service is not configured.")
            )
        }
        self.bandwidth = bandwidth ?? { _ in
            AsyncThrowingStream { continuation in
                continuation.finish()
            }
        }
    }

    public static let live: DiagnosticsClient = {
        let runner = CommandRunner()
        let sockets = SocketProbeService()
        let serviceAuth = ServiceAuthProbeService(runner: runner)
        let whois = WhoisService(runner: runner)
        let subnetScan = SubnetScanService()
        let publicIP = PublicIPService()
        let dnsLookup = DNSLookupService(runner: runner)
        let geoIP = GeoIPService()
        let bandwidth = BandwidthService()
        return DiagnosticsClient(
            ping: { host, count, interval in
                try await PingService(runner: runner).run(
                    host: host,
                    count: count,
                    interval: interval
                )
            },
            ports: { host, ports, transport, timeout in
                let service = SocketProbeService(timeoutSeconds: timeout)
                return await service.probe(
                    host: host,
                    ports: ports,
                    transport: transport
                )
            },
            route: { host in
                async let hops = TracerouteService(runner: runner).run(host: host)
                async let defaultRoute = DefaultRouteService(runner: runner).current()
                return try await RouteSnapshot(
                    hops: hops,
                    defaultRoute: defaultRoute
                )
            },
            interfaces: {
                InterfaceService.snapshot()
            },
            portStream: { host, ports, transport, timeout, concurrency in
                SocketProbeService(timeoutSeconds: timeout).stream(
                    host: host,
                    ports: ports,
                    transport: transport,
                    maxConcurrency: concurrency
                )
            },
            serviceAuth: { request in
                try await serviceAuth.probe(request)
            },
            pingStream: { host, count, interval in
                PingStreamService().stream(
                    host: host,
                    count: count,
                    interval: interval
                )
            },
            whois: { query, server in
                try await whois.lookup(query: query, server: server)
            },
            subnetScan: { request in
                subnetScan.stream(request: request)
            },
            publicIP: {
                try await publicIP.fetch()
            },
            dnsLookup: { domain, mode in
                try await dnsLookup.lookup(domain: domain, mode: mode)
            },
            dnsObserve: { domain, mode, duration, interval in
                dnsLookup.observe(
                    domain: domain,
                    mode: mode,
                    durationSeconds: duration,
                    intervalSeconds: interval
                )
            },
            geoIP: { ip in
                try await geoIP.lookup(ip: ip)
            },
            bandwidth: { request in
                bandwidth.stream(request: request)
            }
        )
    }()
}

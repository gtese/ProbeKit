import Darwin
import Foundation

public struct SocketProbeService: Sendable {
    public let timeoutMilliseconds: Int32

    public init(timeoutSeconds: Double = 1.5) {
        timeoutMilliseconds = Int32(timeoutSeconds * 1000)
    }

    public func probe(
        host: String,
        ports: [UInt16],
        transport: TransportProtocol,
        maxConcurrency: Int = 32
    ) async -> [PortProbeResult] {
        var results: [PortProbeResult] = []
        do {
            for try await result in stream(
                host: host,
                ports: ports,
                transport: transport,
                maxConcurrency: maxConcurrency
            ) {
                results.append(result)
            }
        } catch {
            return results.sorted { $0.port < $1.port }
        }
        return results.sorted { $0.port < $1.port }
    }

    public func stream(
        host: String,
        ports: [UInt16],
        transport: TransportProtocol,
        maxConcurrency: Int = 32
    ) -> AsyncThrowingStream<PortProbeResult, Error> {
        guard !ports.isEmpty else {
            return AsyncThrowingStream { continuation in
                continuation.finish()
            }
        }

        let timeoutMilliseconds = self.timeoutMilliseconds
        let endpoints = Self.resolveEndpoints(
            host: host,
            socketType: transport == .tcp ? SOCK_STREAM : SOCK_DGRAM,
            protocolNumber: transport == .tcp ? IPPROTO_TCP : IPPROTO_UDP
        )
        let workerLimit = max(1, min(maxConcurrency, 128))

        return AsyncThrowingStream { continuation in
            let worker = Task {
                await withTaskGroup(of: PortProbeResult.self) { group in
                    var iterator = ports.makeIterator()
                    let initialCount = min(workerLimit, ports.count)

                    for _ in 0..<initialCount {
                        if let port = iterator.next() {
                            addTask(
                                to: &group,
                                endpoints: endpoints,
                                port: port,
                                transport: transport,
                                timeoutMilliseconds: timeoutMilliseconds
                            )
                        }
                    }

                    while let result = await group.next() {
                        if Task.isCancelled {
                            group.cancelAll()
                            break
                        }
                        continuation.yield(result)
                        if let port = iterator.next() {
                            addTask(
                                to: &group,
                                endpoints: endpoints,
                                port: port,
                                transport: transport,
                                timeoutMilliseconds: timeoutMilliseconds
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
        to group: inout TaskGroup<PortProbeResult>,
        endpoints: [ResolvedEndpoint],
        port: UInt16,
        transport: TransportProtocol,
        timeoutMilliseconds: Int32
    ) {
        group.addTask {
            switch transport {
            case .tcp:
                await Task.detached {
                    Self.probeTCPSynchronously(
                        endpoints: endpoints,
                        port: port,
                        timeoutMilliseconds: timeoutMilliseconds
                    )
                }.value
            case .udp:
                await Task.detached {
                    Self.probeUDPSynchronously(
                        endpoints: endpoints,
                        port: port,
                        timeoutMilliseconds: timeoutMilliseconds
                    )
                }.value
            }
        }
    }

    private static func probeTCPSynchronously(
        endpoints: [ResolvedEndpoint],
        port: UInt16,
        timeoutMilliseconds: Int32
    ) -> PortProbeResult {
        let started = DispatchTime.now().uptimeNanoseconds
        var sawRefused = false
        var sawUnreachable = false
        var outcomes: [TCPProbeOutcome] = []

        for endpoint in endpoints {
            outcomes.append(
                endpoint.withAddress(port: port) { address in
                    connectTCP(
                        address: address,
                        timeoutMilliseconds: timeoutMilliseconds
                    )
                }
            )
        }

        for outcome in outcomes {
            switch outcome {
            case .open:
                return result(
                    port: port,
                    transport: .tcp,
                    outcome: .open,
                    latency: elapsedMilliseconds(since: started),
                    detail: L10n.t("TCP 三次握手成功，端口正在监听。", "TCP handshake succeeded; the port is listening.")
                )
            case .refused:
                sawRefused = true
            case .unreachable:
                sawUnreachable = true
            case .timeout:
                break
            }
        }

        if sawRefused {
            return result(
                port: port,
                transport: .tcp,
                outcome: .refused,
                latency: elapsedMilliseconds(since: started),
                detail: L10n.t("目标主机拒绝连接，端口未监听。", "The target refused the connection; no listener is present.")
            )
        }
        if sawUnreachable {
            return result(
                port: port,
                transport: .tcp,
                outcome: TCPProbeOutcome.unreachable,
                latency: elapsedMilliseconds(since: started),
                detail: L10n.t("本机或网络返回“主机/网络不可达”。", "Local host or network returned host/network unreachable.")
            )
        }
        return result(
            port: port,
            transport: .tcp,
            outcome: .timeout,
            latency: nil,
            detail: L10n.t("等待超时，端口可能被防火墙过滤。", "Timed out; the port may be filtered by a firewall.")
        )
    }

    private static func probeUDPSynchronously(
        endpoints: [ResolvedEndpoint],
        port: UInt16,
        timeoutMilliseconds: Int32
    ) -> PortProbeResult {
        let started = DispatchTime.now().uptimeNanoseconds
        var sawUnreachable = false
        var sawNoResponse = false
        var outcomes: [UDPAttempt] = []
        let profile = UDPProbeCatalog.profile(for: port)
        let payload = profile?.payload
            ?? Array("MacNetworkTool UDP probe v2\n".utf8)

        for endpoint in endpoints {
            outcomes.append(
                endpoint.withAddress(port: port) { address in
                    probeUDP(
                        address: address,
                        payload: payload,
                        timeoutMilliseconds: timeoutMilliseconds
                    )
                }
            )
        }

        for attempt in outcomes {
            switch attempt.outcome {
            case .response:
                let detail: String
                if let profile {
                    detail = L10n.t(
                        "收到 \(profile.name) 协议响应（\(attempt.responseBytes ?? 0) 字节），确认服务可达。",
                        "Received a \(profile.name) response (\(attempt.responseBytes ?? 0) bytes); the service is reachable."
                    )
                } else {
                    detail = L10n.t(
                        "收到远端 UDP 数据（\(attempt.responseBytes ?? 0) 字节），确认有服务响应。",
                        "Received \(attempt.responseBytes ?? 0) bytes of UDP data; a service responded."
                    )
                }
                return result(
                    port: port,
                    transport: .udp,
                    outcome: .response,
                    latency: elapsedMilliseconds(since: started),
                    detail: detail
                )
            case .unreachable:
                sawUnreachable = true
            case .noResponse:
                sawNoResponse = true
            case .failed:
                break
            }
        }

        if sawUnreachable {
            return result(
                port: port,
                transport: .udp,
                outcome: UDPProbeOutcome.unreachable,
                latency: elapsedMilliseconds(since: started),
                detail: L10n.t("收到 ICMP 端口不可达或连接错误。", "Received ICMP port unreachable or a socket connection error.")
            )
        }
        if sawNoResponse {
            let detail = profile.map {
                L10n.t(
                    "已发送 \($0.name) 特征探测包，但超时内未收到响应；端口可能开放、静默或被过滤。",
                    "Sent a \($0.name) probe but received no reply before timeout; the port may be open, silent or filtered."
                )
            } ?? L10n.t(
                "探测包已发送但未收到响应；端口可能开放、被过滤或服务选择静默。",
                "The probe was sent but no reply arrived; the port may be open, filtered or intentionally silent."
            )
            return result(
                port: port,
                transport: .udp,
                outcome: .noResponse,
                latency: nil,
                detail: detail
            )
        }
        return result(
            port: port,
            transport: .udp,
            outcome: .failed,
            latency: nil,
            detail: L10n.t("无法解析主机、建立本地路由或发送探测包。", "Could not resolve the host, establish a route or send the probe.")
        )
    }

    private static func resolveEndpoints(
        host: String,
        socketType: Int32,
        protocolNumber: Int32
    ) -> [ResolvedEndpoint] {
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = socketType
        hints.ai_protocol = protocolNumber
        var result: UnsafeMutablePointer<addrinfo>?

        let status = host.withCString { hostPointer in
            getaddrinfo(hostPointer, nil, &hints, &result)
        }
        guard status == 0, let first = result else {
            return []
        }
        defer { freeaddrinfo(first) }

        var endpoints: [ResolvedEndpoint] = []
        var cursor: UnsafeMutablePointer<addrinfo>? = first
        while let info = cursor {
            if let address = info.pointee.ai_addr {
                let length = Int(info.pointee.ai_addrlen)
                var storage = sockaddr_storage()
                withUnsafeMutableBytes(of: &storage) { destination in
                    destination.copyBytes(
                        from: UnsafeRawBufferPointer(start: address, count: length)
                    )
                }
                endpoints.append(
                    ResolvedEndpoint(
                        storage: storage,
                        length: info.pointee.ai_addrlen
                    )
                )
            }
            cursor = info.pointee.ai_next
        }
        return endpoints
    }

    private static func connectTCP(
        address: UnsafeMutablePointer<sockaddr>,
        timeoutMilliseconds: Int32
    ) -> TCPProbeOutcome {
        let descriptor = socket(
            Int32(address.pointee.sa_family),
            SOCK_STREAM,
            IPPROTO_TCP
        )
        guard descriptor >= 0 else {
            return .unreachable
        }
        defer { close(descriptor) }

        let originalFlags = fcntl(descriptor, F_GETFL, 0)
        _ = fcntl(descriptor, F_SETFL, originalFlags | O_NONBLOCK)
        let connectResult = Darwin.connect(
            descriptor,
            address,
            socklen_t(address.pointee.sa_len)
        )
        if connectResult == 0 {
            return .open
        }
        guard errno == EINPROGRESS else {
            return classifyConnectError(errno)
        }

        var event = pollfd(
            fd: descriptor,
            events: Int16(POLLOUT),
            revents: 0
        )
        let pollResult = Darwin.poll(&event, 1, timeoutMilliseconds)
        guard pollResult > 0 else {
            return .timeout
        }

        var socketError: Int32 = 0
        var length = socklen_t(MemoryLayout<Int32>.size)
        let optionResult = getsockopt(
            descriptor,
            SOL_SOCKET,
            SO_ERROR,
            &socketError,
            &length
        )
        guard optionResult == 0 else {
            return .unreachable
        }
        return socketError == 0 ? .open : classifyConnectError(socketError)
    }

    private static func probeUDP(
        address: UnsafeMutablePointer<sockaddr>,
        payload: [UInt8],
        timeoutMilliseconds: Int32
    ) -> UDPAttempt {
        let descriptor = socket(
            Int32(address.pointee.sa_family),
            SOCK_DGRAM,
            IPPROTO_UDP
        )
        guard descriptor >= 0 else {
            return UDPAttempt(outcome: .failed, responseBytes: nil)
        }
        defer { close(descriptor) }

        guard Darwin.connect(
            descriptor,
            address,
            socklen_t(address.pointee.sa_len)
        ) == 0 else {
            return UDPAttempt(outcome: .unreachable, responseBytes: nil)
        }

        let sent = payload.withUnsafeBytes { buffer in
            Darwin.send(descriptor, buffer.baseAddress, payload.count, 0)
        }
        guard sent == payload.count else {
            return UDPAttempt(
                outcome: errno == ECONNREFUSED ? .unreachable : .failed,
                responseBytes: nil
            )
        }

        var event = pollfd(
            fd: descriptor,
            events: Int16(POLLIN),
            revents: 0
        )
        let pollResult = Darwin.poll(&event, 1, timeoutMilliseconds)
        guard pollResult > 0 else {
            return UDPAttempt(outcome: .noResponse, responseBytes: nil)
        }

        var response = [UInt8](repeating: 0, count: 2048)
        let responseCapacity = response.count
        let received = response.withUnsafeMutableBytes { buffer in
            Darwin.recv(descriptor, buffer.baseAddress, responseCapacity, 0)
        }
        if received >= 0 {
            return UDPAttempt(outcome: .response, responseBytes: received)
        }
        return UDPAttempt(
            outcome: errno == ECONNREFUSED ? .unreachable : .failed,
            responseBytes: nil
        )
    }

    private static func classifyConnectError(_ code: Int32) -> TCPProbeOutcome {
        switch code {
        case ECONNREFUSED:
            .refused
        case EHOSTUNREACH, ENETUNREACH, EADDRNOTAVAIL:
            .unreachable
        default:
            .timeout
        }
    }

    private struct ResolvedEndpoint: @unchecked Sendable {
        var storage: sockaddr_storage
        let length: socklen_t

        func withAddress<T>(
            port: UInt16,
            _ body: (UnsafeMutablePointer<sockaddr>) -> T
        ) -> T {
            var mutableStorage = storage
            switch Int32(storage.ss_family) {
            case AF_INET:
                withUnsafeMutablePointer(to: &mutableStorage) { pointer in
                    pointer.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { address in
                        address.pointee.sin_port = port.bigEndian
                    }
                }
            case AF_INET6:
                withUnsafeMutablePointer(to: &mutableStorage) { pointer in
                    pointer.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { address in
                        address.pointee.sin6_port = port.bigEndian
                    }
                }
            default:
                break
            }

            return withUnsafeMutablePointer(to: &mutableStorage) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { address in
                    body(address)
                }
            }
        }
    }

    private struct UDPAttempt: Sendable {
        let outcome: UDPProbeOutcome
        let responseBytes: Int?
    }

    private static func result(
        port: UInt16,
        transport: TransportProtocol,
        outcome: TCPProbeOutcome,
        latency: Double?,
        detail: String
    ) -> PortProbeResult {
        PortProbeResult(
            port: port,
            transport: transport,
            outcome: outcome.title,
            latencyMilliseconds: latency,
            detail: detail
        )
    }

    private static func result(
        port: UInt16,
        transport: TransportProtocol,
        outcome: UDPProbeOutcome,
        latency: Double?,
        detail: String
    ) -> PortProbeResult {
        PortProbeResult(
            port: port,
            transport: transport,
            outcome: outcome.title,
            latencyMilliseconds: latency,
            detail: detail
        )
    }

    private static func elapsedMilliseconds(since start: UInt64) -> Double {
        let elapsed = DispatchTime.now().uptimeNanoseconds - start
        return Double(elapsed) / 1_000_000
    }
}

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
        transport: TransportProtocol
    ) async -> [PortProbeResult] {
        guard !ports.isEmpty else {
            return []
        }

        return await withTaskGroup(of: PortProbeResult.self) { group in
            var iterator = ports.makeIterator()
            var results: [PortProbeResult] = []
            let initialCount = min(32, ports.count)

            for _ in 0..<initialCount {
                if let port = iterator.next() {
                    addTask(
                        to: &group,
                        host: host,
                        port: port,
                        transport: transport
                    )
                }
            }

            while let result = await group.next() {
                results.append(result)
                if !Task.isCancelled, let port = iterator.next() {
                    addTask(
                        to: &group,
                        host: host,
                        port: port,
                        transport: transport
                    )
                }
            }
            return results.sorted { $0.port < $1.port }
        }
    }

    private func addTask(
        to group: inout TaskGroup<PortProbeResult>,
        host: String,
        port: UInt16,
        transport: TransportProtocol
    ) {
        let timeoutMilliseconds = self.timeoutMilliseconds
        group.addTask {
            switch transport {
            case .tcp:
                await Task.detached {
                    Self.probeTCPSynchronously(
                        host: host,
                        port: port,
                        timeoutMilliseconds: timeoutMilliseconds
                    )
                }.value
            case .udp:
                await Task.detached {
                    Self.probeUDPSynchronously(
                        host: host,
                        port: port,
                        timeoutMilliseconds: timeoutMilliseconds
                    )
                }.value
            }
        }
    }

    private static func probeTCPSynchronously(
        host: String,
        port: UInt16,
        timeoutMilliseconds: Int32
    ) -> PortProbeResult {
        let started = DispatchTime.now().uptimeNanoseconds
        var sawRefused = false
        var sawUnreachable = false

        let outcomes = withResolvedAddresses(
            host: host,
            port: port,
            socketType: SOCK_STREAM,
            protocolNumber: IPPROTO_TCP
        ) { address in
            connectTCP(
                address: address,
                timeoutMilliseconds: timeoutMilliseconds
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
                    detail: "TCP 三次握手成功，端口正在监听。"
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
                detail: "目标主机拒绝连接，端口未监听。"
            )
        }
        if sawUnreachable {
            return result(
                port: port,
                transport: .tcp,
                outcome: TCPProbeOutcome.unreachable,
                latency: elapsedMilliseconds(since: started),
                detail: "本机或网络返回“主机/网络不可达”。"
            )
        }
        return result(
            port: port,
            transport: .tcp,
            outcome: .timeout,
            latency: nil,
            detail: "等待超时，端口可能被防火墙过滤。"
        )
    }

    private static func probeUDPSynchronously(
        host: String,
        port: UInt16,
        timeoutMilliseconds: Int32
    ) -> PortProbeResult {
        let started = DispatchTime.now().uptimeNanoseconds
        var sawUnreachable = false
        var sawNoResponse = false

        let outcomes = withResolvedAddresses(
            host: host,
            port: port,
            socketType: SOCK_DGRAM,
            protocolNumber: IPPROTO_UDP
        ) { address in
            probeUDP(
                address: address,
                timeoutMilliseconds: timeoutMilliseconds
            )
        }

        for outcome in outcomes {
            switch outcome {
            case .response:
                return result(
                    port: port,
                    transport: .udp,
                    outcome: .response,
                    latency: elapsedMilliseconds(since: started),
                    detail: "收到远端 UDP 数据，确认有服务在响应。"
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
                detail: "收到 ICMP 端口不可达或连接错误。"
            )
        }
        if sawNoResponse {
            return result(
                port: port,
                transport: .udp,
                outcome: .noResponse,
                latency: nil,
                detail: "探测包已发送但未收到响应；端口可能开放、被过滤或服务选择静默。"
            )
        }
        return result(
            port: port,
            transport: .udp,
            outcome: .failed,
            latency: nil,
            detail: "无法解析主机、建立本地路由或发送探测包。"
        )
    }

    private static func withResolvedAddresses<T>(
        host: String,
        port: UInt16,
        socketType: Int32,
        protocolNumber: Int32,
        body: (UnsafeMutablePointer<sockaddr>) -> T
    ) -> [T] {
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = socketType
        hints.ai_protocol = protocolNumber
        var result: UnsafeMutablePointer<addrinfo>?

        let status = host.withCString { hostPointer in
            String(port).withCString { servicePointer in
                getaddrinfo(hostPointer, servicePointer, &hints, &result)
            }
        }
        guard status == 0, let first = result else {
            return []
        }
        defer { freeaddrinfo(first) }

        var outputs: [T] = []
        var cursor: UnsafeMutablePointer<addrinfo>? = first
        while let info = cursor {
            if let address = info.pointee.ai_addr {
                outputs.append(body(address))
            }
            cursor = info.pointee.ai_next
        }
        return outputs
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
        timeoutMilliseconds: Int32
    ) -> UDPProbeOutcome {
        let descriptor = socket(
            Int32(address.pointee.sa_family),
            SOCK_DGRAM,
            IPPROTO_UDP
        )
        guard descriptor >= 0 else {
            return .failed
        }
        defer { close(descriptor) }

        guard Darwin.connect(
            descriptor,
            address,
            socklen_t(address.pointee.sa_len)
        ) == 0 else {
            return .unreachable
        }

        let payload = Array("NetProbe probe\n".utf8)
        let sent = payload.withUnsafeBytes { buffer in
            Darwin.send(descriptor, buffer.baseAddress, payload.count, 0)
        }
        guard sent == payload.count else {
            return errno == ECONNREFUSED ? .unreachable : .failed
        }

        var event = pollfd(
            fd: descriptor,
            events: Int16(POLLIN),
            revents: 0
        )
        let pollResult = Darwin.poll(&event, 1, timeoutMilliseconds)
        guard pollResult > 0 else {
            return .noResponse
        }

        var response = [UInt8](repeating: 0, count: 2048)
        let responseCapacity = response.count
        let received = response.withUnsafeMutableBytes { buffer in
            Darwin.recv(descriptor, buffer.baseAddress, responseCapacity, 0)
        }
        if received >= 0 {
            return .response
        }
        return errno == ECONNREFUSED ? .unreachable : .failed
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

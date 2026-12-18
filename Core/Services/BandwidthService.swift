import Darwin
import Foundation

public struct BandwidthService: Sendable {
    private static let magic: [UInt8] = Array("MNTLENS1".utf8)
    private static let chunkSize = 65_536

    public init() {}

    public func stream(
        request: BandwidthRequest
    ) -> AsyncThrowingStream<BandwidthEvent, Error> {
        switch request.mode {
        case .server:
            return serverStream(port: request.port)
        case .client:
            return clientStream(request: request)
        }
    }

    private func serverStream(port: UInt16) -> AsyncThrowingStream<BandwidthEvent, Error> {
        AsyncThrowingStream { continuation in
            let runtime = BandwidthServerRuntime()
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let boundPort = try runtime.listen(port: port)
                    continuation.yield(.listening(port: boundPort))
                } catch {
                    continuation.finish(throwing: error)
                    return
                }

                while !runtime.isCancelled {
                    let descriptor = runtime.listener
                    var event = pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0)
                    let ready = Darwin.poll(&event, 1, 250)
                    if ready <= 0 {
                        continue
                    }
                    let client = Darwin.accept(descriptor, nil, nil)
                    guard client >= 0 else {
                        continue
                    }
                    Self.setNoSigPipe(client)
                    let streamID = runtime.register(client)
                    DispatchQueue.global(qos: .userInitiated).async {
                        Self.handleServerConnection(
                            client,
                            streamID: streamID,
                            runtime: runtime,
                            continuation: continuation
                        )
                        runtime.unregister(client)
                    }
                }
                runtime.closeClients()
                continuation.finish()
            }
            continuation.onTermination = { @Sendable _ in
                runtime.cancel()
            }
        }
    }

    private static func handleServerConnection(
        _ client: Int32,
        streamID: Int,
        runtime: BandwidthServerRuntime,
        continuation: AsyncThrowingStream<BandwidthEvent, Error>.Continuation
    ) {
        defer { close(client) }
        guard let header = readExactly(client, count: 16, timeoutMilliseconds: 5_000),
              Array(header.prefix(8)) == magic else {
            return
        }
        let direction: BandwidthDirection = header[8] == 0 ? .upload : .download
        let started = Date()
        var bytes: Int64 = 0
        var lastReport = Date.distantPast
        let buffer = [UInt8](repeating: 0x5A, count: chunkSize)

        while !runtime.isCancelled {
            let transferred: Int
            if direction == .upload {
                var event = pollfd(fd: client, events: Int16(POLLIN), revents: 0)
                guard Darwin.poll(&event, 1, 250) > 0 else {
                    continue
                }
                var mutable = buffer
                transferred = mutable.withUnsafeMutableBytes {
                    Darwin.recv(client, $0.baseAddress, $0.count, 0)
                }
            } else {
                transferred = buffer.withUnsafeBytes {
                    Darwin.send(client, $0.baseAddress, $0.count, 0)
                }
            }
            guard transferred > 0 else {
                break
            }
            bytes += Int64(transferred)
            let elapsed = Date().timeIntervalSince(started)
            if Date().timeIntervalSince(lastReport) >= 0.25 {
                lastReport = Date()
                continuation.yield(
                    .progress(snapshot(
                        streamID: streamID,
                        direction: direction,
                        bytes: bytes,
                        elapsed: elapsed
                    ))
                )
            }
        }
        let duration = max(Date().timeIntervalSince(started), 0.001)
        if bytes > 0 {
            continuation.yield(
                .progress(snapshot(
                    streamID: streamID,
                    direction: direction,
                    bytes: bytes,
                    elapsed: duration
                ))
            )
            continuation.yield(
                .completed(
                    BandwidthResult(
                        mode: .server,
                        direction: direction,
                        totalBytes: bytes,
                        durationSeconds: duration,
                        megabitsPerSecond: mbps(bytes: bytes, seconds: duration),
                        streams: 1
                    )
                )
            )
        }
    }

    private func clientStream(
        request: BandwidthRequest
    ) -> AsyncThrowingStream<BandwidthEvent, Error> {
        AsyncThrowingStream { continuation in
            let worker = Task {
                let started = Date()
                let totalBytes = await withTaskGroup(of: Int64.self) { group in
                    for streamID in 0..<max(request.streams, 1) {
                        group.addTask {
                            await Self.runClientStream(
                                streamID: streamID,
                                request: request,
                                continuation: continuation
                            )
                        }
                    }
                    var total: Int64 = 0
                    for await bytes in group {
                        total += bytes
                    }
                    return total
                }
                let duration = max(Date().timeIntervalSince(started), 0.001)
                if !Task.isCancelled {
                    continuation.yield(
                        .completed(
                            BandwidthResult(
                                mode: .client,
                                direction: request.direction,
                                totalBytes: totalBytes,
                                durationSeconds: duration,
                                megabitsPerSecond: Self.mbps(
                                    bytes: totalBytes,
                                    seconds: duration
                                ),
                                streams: max(request.streams, 1)
                            )
                        )
                    )
                }
                continuation.finish()
            }
            continuation.onTermination = { @Sendable _ in
                worker.cancel()
            }
        }
    }

    private static func runClientStream(
        streamID: Int,
        request: BandwidthRequest,
        continuation: AsyncThrowingStream<BandwidthEvent, Error>.Continuation
    ) async -> Int64 {
        guard let descriptor = connectClient(host: request.host, port: request.port) else {
            return 0
        }
        defer { close(descriptor) }
        setNoSigPipe(descriptor)

        var header = magic
        header.append(request.direction == .upload ? 0 : 1)
        header.append(contentsOf: [UInt8](repeating: 0, count: 7))
        guard writeAll(descriptor, header) else {
            return 0
        }

        let started = Date()
        let deadline = started.addingTimeInterval(request.durationSeconds)
        var lastReport = Date.distantPast
        var bytes: Int64 = 0
        let buffer = [UInt8](repeating: 0x5A, count: chunkSize)

        while !Task.isCancelled, Date() < deadline {
            let transferred: Int
            if request.direction == .upload {
                transferred = buffer.withUnsafeBytes {
                    Darwin.send(descriptor, $0.baseAddress, $0.count, 0)
                }
            } else {
                var mutable = [UInt8](repeating: 0, count: chunkSize)
                transferred = mutable.withUnsafeMutableBytes {
                    Darwin.recv(descriptor, $0.baseAddress, $0.count, 0)
                }
            }
            guard transferred > 0 else {
                break
            }
            bytes += Int64(transferred)
            let elapsed = Date().timeIntervalSince(started)
            if Date().timeIntervalSince(lastReport) >= 0.25 {
                lastReport = Date()
                continuation.yield(
                    .progress(mainSnapshot(
                        streamID: streamID,
                        direction: request.direction,
                        bytes: bytes,
                        elapsed: elapsed
                    ))
                )
            }
        }
        let elapsed = max(Date().timeIntervalSince(started), 0.001)
        continuation.yield(
            .progress(mainSnapshot(
                streamID: streamID,
                direction: request.direction,
                bytes: bytes,
                elapsed: elapsed
            ))
        )
        return bytes
    }

    private static func snapshot(
        streamID: Int,
        direction: BandwidthDirection,
        bytes: Int64,
        elapsed: Double
    ) -> BandwidthSnapshot {
        BandwidthSnapshot(
            streamID: streamID,
            direction: direction,
            bytes: bytes,
            elapsedSeconds: elapsed,
            megabitsPerSecond: mbps(bytes: bytes, seconds: elapsed)
        )
    }

    private static func mainSnapshot(
        streamID: Int,
        direction: BandwidthDirection,
        bytes: Int64,
        elapsed: Double
    ) -> BandwidthSnapshot {
        snapshot(streamID: streamID, direction: direction, bytes: bytes, elapsed: elapsed)
    }

    private static func mbps(bytes: Int64, seconds: Double) -> Double {
        Double(bytes) * 8 / max(seconds, 0.001) / 1_000_000
    }

    private static func connectClient(host: String, port: UInt16) -> Int32? {
        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        hints.ai_protocol = IPPROTO_TCP
        var result: UnsafeMutablePointer<addrinfo>?
        let status = host.withCString { hostPointer in
            String(port).withCString { servicePointer in
                getaddrinfo(hostPointer, servicePointer, &hints, &result)
            }
        }
        guard status == 0, let first = result else {
            return nil
        }
        defer { freeaddrinfo(first) }

        var cursor: UnsafeMutablePointer<addrinfo>? = first
        while let info = cursor {
            let descriptor = socket(
                info.pointee.ai_family,
                info.pointee.ai_socktype,
                info.pointee.ai_protocol
            )
            if descriptor >= 0 {
                if Darwin.connect(
                    descriptor,
                    info.pointee.ai_addr,
                    info.pointee.ai_addrlen
                ) == 0 {
                    return descriptor
                }
                close(descriptor)
            }
            cursor = info.pointee.ai_next
        }
        return nil
    }

    private static func writeAll(_ descriptor: Int32, _ bytes: [UInt8]) -> Bool {
        bytes.withUnsafeBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let written = Darwin.send(
                    descriptor,
                    buffer.baseAddress?.advanced(by: offset),
                    buffer.count - offset,
                    0
                )
                guard written > 0 else {
                    return false
                }
                offset += written
            }
            return true
        }
    }

    private static func readExactly(
        _ descriptor: Int32,
        count: Int,
        timeoutMilliseconds: Int32
    ) -> [UInt8]? {
        var output = [UInt8](repeating: 0, count: count)
        var offset = 0
        let deadline = Date().addingTimeInterval(Double(timeoutMilliseconds) / 1000)
        while offset < count {
            var event = pollfd(fd: descriptor, events: Int16(POLLIN), revents: 0)
            guard Darwin.poll(&event, 1, 250) > 0 else {
                if Date() > deadline {
                    return nil
                }
                continue
            }
            let received = output.withUnsafeMutableBytes {
                Darwin.recv(
                    descriptor,
                    $0.baseAddress?.advanced(by: offset),
                    count - offset,
                    0
                )
            }
            guard received > 0 else {
                return nil
            }
            offset += received
        }
        return output
    }

    private static func setNoSigPipe(_ descriptor: Int32) {
        var one: Int32 = 1
        setsockopt(
            descriptor,
            SOL_SOCKET,
            SO_NOSIGPIPE,
            &one,
            socklen_t(MemoryLayout<Int32>.size)
        )
    }
}

private final class BandwidthServerRuntime: @unchecked Sendable {
    private let lock = NSLock()
    private var listenerFD: Int32 = -1
    private var clients = Set<Int32>()
    private var nextStreamID = 0
    private var cancelled = false

    var listener: Int32 {
        lock.lock()
        defer { lock.unlock() }
        return listenerFD
    }

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func listen(port: UInt16) throws -> UInt16 {
        let descriptor = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP)
        guard descriptor >= 0 else {
            throw ProbeError.message(L10n.t("无法创建服务端 Socket。", "Unable to create server socket."))
        }
        var reuse: Int32 = 1
        setsockopt(
            descriptor,
            SOL_SOCKET,
            SO_REUSEADDR,
            &reuse,
            socklen_t(MemoryLayout<Int32>.size)
        )
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr = in_addr(s_addr: INADDR_ANY)
        let bindResult = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(descriptor, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindResult == 0, Darwin.listen(descriptor, 64) == 0 else {
            close(descriptor)
            throw ProbeError.message(L10n.t("无法监听端口 \(port)。", "Unable to listen on port \(port)."))
        }
        var bound = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &bound) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                getsockname(descriptor, $0, &length)
            }
        }
        lock.lock()
        listenerFD = descriptor
        lock.unlock()
        return UInt16(bigEndian: bound.sin_port)
    }

    func register(_ descriptor: Int32) -> Int {
        lock.lock()
        clients.insert(descriptor)
        let id = nextStreamID
        nextStreamID += 1
        lock.unlock()
        return id
    }

    func unregister(_ descriptor: Int32) {
        lock.lock()
        clients.remove(descriptor)
        lock.unlock()
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let listener = listenerFD
        let openClients = clients
        listenerFD = -1
        lock.unlock()
        if listener >= 0 {
            shutdown(listener, SHUT_RDWR)
            close(listener)
        }
        openClients.forEach { shutdown($0, SHUT_RDWR) }
    }

    func closeClients() {
        lock.lock()
        let openClients = clients
        clients.removeAll()
        lock.unlock()
        openClients.forEach { shutdown($0, SHUT_RDWR) }
    }
}

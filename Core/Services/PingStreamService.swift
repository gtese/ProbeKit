import Darwin
import Foundation

public struct PingStreamService: Sendable {
    public init() {}

    public func stream(
        host: String,
        count: Int?,
        interval: Double
    ) -> AsyncThrowingStream<PingStreamEvent, Error> {
        AsyncThrowingStream { continuation in
            let processBox = PingProcessBox()
            DispatchQueue.global(qos: .userInitiated).async {
                guard !processBox.isCancelled else {
                    continuation.finish()
                    return
                }

                let process = Process()
                let stdoutPipe = Pipe()
                let stderrPipe = Pipe()
                process.executableURL = URL(fileURLWithPath: "/sbin/ping")
                var arguments = ["-n"]
                if let count {
                    arguments.append(contentsOf: ["-c", "\(count)"])
                }
                arguments.append(contentsOf: [
                    "-i", String(format: "%.1f", interval),
                    "-W", "1000",
                    host
                ])
                process.arguments = arguments
                process.standardOutput = stdoutPipe
                process.standardError = stderrPipe

                do {
                    try process.run()
                    processBox.set(process)
                    if processBox.isCancelled {
                        process.terminate()
                    }
                    try? stdoutPipe.fileHandleForWriting.close()
                    try? stderrPipe.fileHandleForWriting.close()
                } catch {
                    continuation.finish(throwing: error)
                    return
                }

                let collector = PingStreamCollector(continuation: continuation)
                let readers = DispatchGroup()
                readers.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    Self.read(
                        stdoutPipe.fileHandleForReading,
                        onData: { collector.consumeStdout($0) },
                        onEnd: { collector.finishStdout() }
                    )
                    readers.leave()
                }
                readers.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    Self.read(
                        stderrPipe.fileHandleForReading,
                        onData: { collector.consumeStderr($0) },
                        onEnd: {}
                    )
                    readers.leave()
                }

                process.waitUntilExit()
                readers.wait()

                if processBox.isCancelled {
                    continuation.finish()
                    return
                }

                let output = collector.finalOutput
                let result = PingParser.parse(output)
                if result.summary != nil || !result.samples.isEmpty {
                    continuation.yield(.completed(result))
                } else {
                    let detail = collector.stderr.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    )
                    continuation.yield(
                        .failed(
                            detail.isEmpty
                                ? L10n.t("Ping 未返回可解析结果。", "Ping returned no parseable result.")
                                : detail
                        )
                    )
                }
                continuation.finish()
            }
            continuation.onTermination = { @Sendable _ in
                processBox.cancel()
            }
        }
    }

    private static func read(
        _ handle: FileHandle,
        onData: (Data) -> Void,
        onEnd: () -> Void
    ) {
        let descriptor = handle.fileDescriptor
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = buffer.withUnsafeMutableBytes { storage in
                Darwin.read(
                    descriptor,
                    storage.baseAddress,
                    storage.count
                )
            }
            if count > 0 {
                onData(Data(buffer.prefix(count)))
                continue
            }
            if count < 0, errno == EINTR {
                continue
            }
            if count <= 0 {
                break
            }
        }
        onEnd()
    }
}

private final class PingStreamCollector: @unchecked Sendable {
    private let lock = NSLock()
    private let continuation: AsyncThrowingStream<PingStreamEvent, Error>.Continuation
    private var stdoutBuffer = Data()
    private var stdoutText = ""
    private var stderrStorage = ""
    private var emittedSequences = Set<Int>()

    init(
        continuation: AsyncThrowingStream<PingStreamEvent, Error>.Continuation
    ) {
        self.continuation = continuation
    }

    var stderr: String {
        lock.lock()
        defer { lock.unlock() }
        return stderrStorage
    }

    var finalOutput: String {
        lock.lock()
        defer { lock.unlock() }
        return stdoutText + "\n" + stderrStorage
    }

    func consumeStdout(_ data: Data) {
        lock.lock()
        defer { lock.unlock() }
        stdoutBuffer.append(data)
        emitCompleteLines()
    }

    func finishStdout() {
        lock.lock()
        defer { lock.unlock() }
        if !stdoutBuffer.isEmpty {
            emitLine(stdoutBuffer)
            stdoutBuffer.removeAll(keepingCapacity: false)
        }
    }

    func consumeStderr(_ data: Data) {
        lock.lock()
        defer { lock.unlock() }
        stderrStorage += String(decoding: data, as: UTF8.self)
    }

    private func emitCompleteLines() {
        while let newline = stdoutBuffer.firstIndex(of: 0x0A) {
            let lineData = stdoutBuffer.prefix(upTo: newline)
            emitLine(Data(lineData))
            stdoutBuffer.removeSubrange(...newline)
        }
    }

    private func emitLine(_ data: Data) {
        let line = String(decoding: data, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        stdoutText += line + "\n"
        guard !line.isEmpty else {
            return
        }

        if let sample = PingParser.parseSample(line) {
            guard emittedSequences.insert(sample.sequence).inserted else {
                return
            }
            continuation.yield(.sample(sample))
            return
        }

        if let sequence = PingParser.parseSequence(line),
           emittedSequences.insert(sequence).inserted {
            continuation.yield(.timeout(sequence))
        }
    }
}

private final class PingProcessBox: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?
    private var cancelled = false

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func set(_ process: Process) {
        lock.lock()
        self.process = process
        lock.unlock()
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let runningProcess = process
        lock.unlock()
        if runningProcess?.isRunning == true {
            runningProcess?.terminate()
        }
    }
}

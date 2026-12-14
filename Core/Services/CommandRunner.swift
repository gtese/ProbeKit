import Foundation

public struct CommandResult: Sendable {
    public let status: Int32
    public let stdout: String
    public let stderr: String
}

public final class CommandRunner: @unchecked Sendable {
    private let lock = NSLock()
    private var activeProcess: Process?

    public init() {}

    public func run(
        executable: String,
        arguments: [String],
        standardInput: Data? = nil
    ) async throws -> CommandResult {
        try Task.checkCancellation()

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    let process = Process()
                    let stdoutPipe = Pipe()
                    let stderrPipe = Pipe()
                    let stdinPipe = standardInput == nil ? nil : Pipe()
                    process.executableURL = URL(fileURLWithPath: executable)
                    process.arguments = arguments
                    process.standardInput = stdinPipe
                    process.standardOutput = stdoutPipe
                    process.standardError = stderrPipe

                    self.lock.lock()
                    self.activeProcess = process
                    self.lock.unlock()

                    do {
                        try process.run()
                    } catch {
                        self.clear(process)
                        continuation.resume(throwing: error)
                        return
                    }

                    if let stdinPipe {
                        if let standardInput {
                            try? stdinPipe.fileHandleForWriting.write(
                                contentsOf: standardInput
                            )
                        }
                        try? stdinPipe.fileHandleForWriting.close()
                    }

                    process.waitUntilExit()
                    let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                    let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                    self.clear(process)

                    if Task.isCancelled {
                        continuation.resume(throwing: CancellationError())
                        return
                    }

                    continuation.resume(
                        returning: CommandResult(
                            status: process.terminationStatus,
                            stdout: String(decoding: stdoutData, as: UTF8.self),
                            stderr: String(decoding: stderrData, as: UTF8.self)
                        )
                    )
                }
            }
        } onCancel: {
            self.terminate()
        }
    }

    public func terminate() {
        lock.lock()
        let process = activeProcess
        lock.unlock()
        process?.terminate()
    }

    private func clear(_ process: Process) {
        lock.lock()
        if activeProcess === process {
            activeProcess = nil
        }
        lock.unlock()
    }
}

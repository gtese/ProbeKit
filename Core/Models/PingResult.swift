import Foundation

public struct PingSample: Identifiable, Codable, Equatable, Sendable {
    public let sequence: Int
    public let bytes: Int
    public let ttl: Int
    public let milliseconds: Double

    public var id: Int { sequence }

    public init(sequence: Int, bytes: Int, ttl: Int, milliseconds: Double) {
        self.sequence = sequence
        self.bytes = bytes
        self.ttl = ttl
        self.milliseconds = milliseconds
    }
}

public struct PingSummary: Codable, Equatable, Sendable {
    public let transmitted: Int
    public let received: Int
    public let lossPercent: Double
    public let minimum: Double?
    public let average: Double?
    public let maximum: Double?
    public let standardDeviation: Double?

    public init(
        transmitted: Int,
        received: Int,
        lossPercent: Double,
        minimum: Double?,
        average: Double?,
        maximum: Double?,
        standardDeviation: Double?
    ) {
        self.transmitted = transmitted
        self.received = received
        self.lossPercent = lossPercent
        self.minimum = minimum
        self.average = average
        self.maximum = maximum
        self.standardDeviation = standardDeviation
    }
}

public struct PingResult: Equatable, Sendable {
    public let samples: [PingSample]
    public let summary: PingSummary?

    public init(samples: [PingSample], summary: PingSummary?) {
        self.samples = samples
        self.summary = summary
    }
}

public enum PingTargetStatus: String, Equatable, Sendable {
    case queued
    case running
    case completed
    case failed
    case cancelled
}

public enum PingStreamEvent: Equatable, Sendable {
    case sample(PingSample)
    case timeout(Int)
    case completed(PingResult)
    case failed(String)
}

public struct PingTargetState: Identifiable, Equatable, Sendable {
    public let host: String
    public let targetCount: Int?
    public internal(set) var status: PingTargetStatus
    public internal(set) var samples: [PingSample]
    public internal(set) var timedOutSequences: [Int]
    public internal(set) var progress: Int
    public internal(set) var summary: PingSummary?
    public internal(set) var errorMessage: String?

    public var id: String { host }

    public init(host: String, targetCount: Int?) {
        self.host = host
        self.targetCount = targetCount
        status = .queued
        samples = []
        timedOutSequences = []
        progress = 0
        summary = nil
        errorMessage = nil
    }

    public var result: PingResult {
        PingResult(
            samples: samples.sorted { $0.sequence < $1.sequence },
            summary: summary ?? liveSummary
        )
    }

    public var liveSummary: PingSummary? {
        guard progress > 0 else {
            return nil
        }
        let latencies = samples.map(\.milliseconds)
        let average = latencies.isEmpty
            ? nil
            : latencies.reduce(0, +) / Double(latencies.count)
        let variance = average.map { mean in
            latencies.reduce(0) { $0 + pow($1 - mean, 2) } / Double(latencies.count)
        }
        return PingSummary(
            transmitted: progress,
            received: samples.count,
            lossPercent: Double(progress - samples.count) / Double(progress) * 100,
            minimum: latencies.min(),
            average: average,
            maximum: latencies.max(),
            standardDeviation: variance.map(sqrt)
        )
    }
}

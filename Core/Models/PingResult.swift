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

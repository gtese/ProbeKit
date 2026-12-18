import Foundation

public enum BandwidthMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case client
    case server

    public var id: String { rawValue }
    public var title: String { self == .client ? L10n.t("客户端", "Client") : L10n.t("服务端", "Server") }
}

public enum BandwidthDirection: String, CaseIterable, Identifiable, Codable, Sendable {
    case upload
    case download

    public var id: String { rawValue }
    public var title: String { self == .upload ? L10n.t("上传", "Upload") : L10n.t("下载", "Download") }
}

public struct BandwidthRequest: Equatable, Sendable {
    public let mode: BandwidthMode
    public let direction: BandwidthDirection
    public let host: String
    public let port: UInt16
    public let durationSeconds: Double
    public let streams: Int

    public init(
        mode: BandwidthMode,
        direction: BandwidthDirection,
        host: String,
        port: UInt16,
        durationSeconds: Double,
        streams: Int
    ) {
        self.mode = mode
        self.direction = direction
        self.host = host
        self.port = port
        self.durationSeconds = durationSeconds
        self.streams = streams
    }
}

public struct BandwidthSnapshot: Equatable, Sendable {
    public let streamID: Int
    public let direction: BandwidthDirection
    public let bytes: Int64
    public let elapsedSeconds: Double
    public let megabitsPerSecond: Double

    public init(
        streamID: Int,
        direction: BandwidthDirection,
        bytes: Int64,
        elapsedSeconds: Double,
        megabitsPerSecond: Double
    ) {
        self.streamID = streamID
        self.direction = direction
        self.bytes = bytes
        self.elapsedSeconds = elapsedSeconds
        self.megabitsPerSecond = megabitsPerSecond
    }
}

public struct BandwidthResult: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let mode: BandwidthMode
    public let direction: BandwidthDirection
    public let totalBytes: Int64
    public let durationSeconds: Double
    public let megabitsPerSecond: Double
    public let streams: Int
    public let timestamp: Date

    public init(
        id: UUID = UUID(),
        mode: BandwidthMode,
        direction: BandwidthDirection,
        totalBytes: Int64,
        durationSeconds: Double,
        megabitsPerSecond: Double,
        streams: Int,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.mode = mode
        self.direction = direction
        self.totalBytes = totalBytes
        self.durationSeconds = durationSeconds
        self.megabitsPerSecond = megabitsPerSecond
        self.streams = streams
        self.timestamp = timestamp
    }
}

public enum BandwidthEvent: Equatable, Sendable {
    case listening(port: UInt16)
    case progress(BandwidthSnapshot)
    case completed(BandwidthResult)
}

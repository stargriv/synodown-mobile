import Foundation

public struct ActivityLogEntry: Identifiable, Codable, Equatable, Sendable {
    public enum Level: String, Codable, Sendable {
        case info
        case success
        case warning
        case error
    }

    public var id: UUID
    public var timestamp: Date
    public var message: String
    public var level: Level

    public init(
        id: UUID = UUID(),
        timestamp: Date = .now,
        message: String,
        level: Level
    ) {
        self.id = id
        self.timestamp = timestamp
        self.message = message
        self.level = level
    }
}

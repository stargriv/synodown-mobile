import Foundation

public enum OperationPhase: String, Codable, Sendable {
    case idle
    case authenticating
    case loadingProjects
    case sendingCommand
    case verifyingResponse
    case completed
    case failed
}

public struct OperationUpdate: Equatable, Sendable {
    public var phase: OperationPhase
    public var message: String
    public var isError: Bool
    public var timestamp: Date

    public init(
        phase: OperationPhase,
        message: String,
        isError: Bool = false,
        timestamp: Date = .now
    ) {
        self.phase = phase
        self.message = message
        self.isError = isError
        self.timestamp = timestamp
    }
}

public typealias OperationProgressHandler = @Sendable (OperationUpdate) async -> Void

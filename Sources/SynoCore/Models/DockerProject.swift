import Foundation

public enum ProjectStatus: String, Codable, CaseIterable, Sendable {
    case running = "RUNNING"
    case stopped = "STOPPED"
    case starting = "STARTING"
    case stopping = "STOPPING"
    case missing = "MISSING"
    case unknown = "UNKNOWN"

    public init(rawStatus: String?) {
        let normalized = rawStatus?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? Self.unknown.rawValue
        self = Self(rawValue: normalized) ?? .unknown
    }

    public var displayName: String {
        switch self {
        case .running:
            "Running"
        case .stopped:
            "Stopped"
        case .starting:
            "Starting"
        case .stopping:
            "Stopping"
        case .missing:
            "Missing"
        case .unknown:
            "Unknown"
        }
    }
}

public enum DockerProjectAction: String, Codable, CaseIterable, Sendable {
    case start
    case stop

    public var gerund: String {
        switch self {
        case .start:
            "Starting"
        case .stop:
            "Stopping"
        }
    }

    public var desiredStatus: ProjectStatus {
        switch self {
        case .start:
            .running
        case .stop:
            .stopped
        }
    }
}

public struct DockerProject: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var status: ProjectStatus
    public var lastOperationSummary: String?

    public init(
        id: String,
        name: String,
        status: ProjectStatus,
        lastOperationSummary: String? = nil
    ) {
        self.id = id
        self.name = name
        self.status = status
        self.lastOperationSummary = lastOperationSummary
    }
}

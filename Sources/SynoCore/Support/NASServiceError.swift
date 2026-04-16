import Foundation

public enum NASServiceError: Error, Equatable, LocalizedError, Sendable {
    case invalidConfiguration(String)
    case invalidResponse(String)
    case httpFailure(Int)
    case authenticationFailed
    case shutdownFailed
    case containerManagerStopFailed
    case containerManagerStartFailed
    case projectNotFound(String)
    case networkFailure(String)
    case bulkProjectActionFailed(String)

    public var errorDescription: String? {
        switch self {
        case let .invalidConfiguration(message),
             let .invalidResponse(message),
             let .networkFailure(message),
             let .bulkProjectActionFailed(message):
            message
        case let .httpFailure(statusCode):
            "Request failed with HTTP \(statusCode)."
        case .authenticationFailed:
            "Unable to authenticate with DSM. Check the NAS address, username, and password."
        case .shutdownFailed:
            "DSM rejected the shutdown request."
        case .containerManagerStopFailed:
            "DSM rejected the Container Manager stop request."
        case .containerManagerStartFailed:
            "DSM rejected the Container Manager start request."
        case let .projectNotFound(name):
            "DSM did not return a project named \(name)."
        }
    }
}

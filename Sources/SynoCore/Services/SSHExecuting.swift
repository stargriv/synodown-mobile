import Foundation

public protocol SSHExecuting: Sendable {
    func shutdown(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws
}

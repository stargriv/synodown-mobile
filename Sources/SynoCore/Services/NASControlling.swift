import Foundation

public protocol NASControlling: Sendable {
    func testConnection(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws

    func shutdown(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws

    func fetchContainerManagerStatus(
        using context: NASConnectionContext
    ) async throws -> Bool

    func stopContainerManager(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws

    func startContainerManager(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws

    func fetchProjects(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws -> [DockerProject]

    func performProjectAction(
        _ action: DockerProjectAction,
        projectName: String,
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws -> DockerProject
}

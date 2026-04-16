import Foundation
import SynoCore

actor MockNASController: NASControlling {
    private struct ConfiguredFailure: Sendable {
        let action: DockerProjectAction
        let projectNames: Set<String>

        func reason(for action: DockerProjectAction, projectName: String) -> String? {
            guard self.action == action else { return nil }
            let normalizedName = projectName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard projectNames.contains(normalizedName) else { return nil }
            return "Mock \(action.rawValue) failure for \(projectName)."
        }
    }

    private var containerManagerRunning = true
    private var projects: [DockerProject] = [
        .init(id: "iot", name: "iot", status: .running, lastOperationSummary: "Healthy"),
        .init(id: "jellyfin", name: "jellyfin", status: .stopped, lastOperationSummary: "Stopped by schedule"),
        .init(id: "arr-project", name: "arr-project", status: .running, lastOperationSummary: "Healthy"),
        .init(id: "watchtower", name: "watchtower", status: .stopped, lastOperationSummary: "Idle")
    ]
    private let configuredFailure: ConfiguredFailure?

    init(processInfo: ProcessInfo = .processInfo) {
        let environment = processInfo.environment
        let projectNames = Set(
            environment["UITEST_FAIL_PROJECTS", default: ""]
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .filter { !$0.isEmpty }
        )

        if let rawAction = environment["UITEST_FAIL_ACTION"],
           let action = DockerProjectAction(rawValue: rawAction.lowercased()),
           !projectNames.isEmpty {
            configuredFailure = ConfiguredFailure(action: action, projectNames: projectNames)
        } else {
            configuredFailure = nil
        }
    }

    func testConnection(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws {
        await progress?(OperationUpdate(phase: .authenticating, message: "Authenticating with DSM…"))
        try await Task.sleep(for: .milliseconds(250))
        await progress?(OperationUpdate(phase: .completed, message: "Connection verified."))
    }

    func shutdown(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws {
        await progress?(OperationUpdate(phase: .sendingCommand, message: "Sending shutdown command…"))
        try await Task.sleep(for: .milliseconds(250))
        await progress?(OperationUpdate(phase: .completed, message: "Shutdown initiated successfully."))
    }

    func fetchProjects(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws -> [DockerProject] {
        await progress?(OperationUpdate(phase: .loadingProjects, message: "Refreshing project status…"))
        try await Task.sleep(for: .milliseconds(150))
        if context.useAutoDiscovery {
            return projects.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        return ProjectCatalog.merge(projects: projects, preferredNames: context.normalizedProjectNames)
    }

    func fetchContainerManagerStatus(
        using context: NASConnectionContext
    ) async throws -> Bool {
        containerManagerRunning
    }

    func stopContainerManager(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws {
        await progress?(OperationUpdate(phase: .sendingCommand, message: "Sending Container Manager stop command…"))
        try await Task.sleep(for: .milliseconds(250))
        containerManagerRunning = false
        await progress?(OperationUpdate(phase: .completed, message: "Container Manager stop initiated successfully."))
    }

    func startContainerManager(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws {
        await progress?(OperationUpdate(phase: .sendingCommand, message: "Sending Container Manager start command…"))
        try await Task.sleep(for: .milliseconds(250))
        containerManagerRunning = true
        await progress?(OperationUpdate(phase: .completed, message: "Container Manager started successfully."))
    }

    func performProjectAction(
        _ action: DockerProjectAction,
        projectName: String,
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws -> DockerProject {
        await progress?(OperationUpdate(phase: .sendingCommand, message: "\(action.gerund) \(projectName)…"))
        try await Task.sleep(for: .milliseconds(200))

        guard let index = projects.firstIndex(where: { $0.name == projectName }) else {
            throw NASServiceError.projectNotFound(projectName)
        }

        if let reason = configuredFailure?.reason(for: action, projectName: projectName) {
            throw NASServiceError.invalidResponse(reason)
        }

        projects[index].status = action.desiredStatus
        projects[index].lastOperationSummary = "Mock \(action.rawValue) request completed."
        return projects[index]
    }
}

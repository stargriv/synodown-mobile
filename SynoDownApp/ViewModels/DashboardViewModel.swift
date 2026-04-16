import Foundation
import SwiftUI
import SynoCore

@MainActor
final class DashboardViewModel: ObservableObject {
    @Published var projects: [DockerProject]
    @Published var logs: [ActivityLogEntry] = []
    @Published var connectionStatusText = "Not tested yet"
    @Published var lastConnectionSucceeded: Bool?
    @Published var activeMessage = "Ready"
    @Published var isBusy = false
    @Published var bannerMessage: String?
    @Published var containerManagerIsRunning: Bool?

    private let controller: any NASControlling
    private unowned let settingsStore: SettingsStore

    init(settingsStore: SettingsStore, controller: any NASControlling) {
        self.settingsStore = settingsStore
        self.controller = controller
        self.projects = []
        syncProjectsWithSettings()
    }

    func loadInitialState() async {
        let context = settingsStore.connectionContext()
        guard !context.host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !context.username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !context.password.isEmpty
        else {
            activeMessage = "Add NAS settings, then test the connection."
            return
        }

        await refreshProjects()
        await refreshContainerManagerStatus()
    }

    func persistSettings() {
        do {
            try settingsStore.save()
            syncProjectsWithSettings()
            appendLog("Settings saved to local storage.", level: .success)
        } catch {
            present(error)
        }
    }

    func testConnection() async {
        lastConnectionSucceeded = nil

        await runOperation(
            successMessage: "Connection test succeeded.",
            failure: { [self] in
                lastConnectionSucceeded = false
                connectionStatusText = "Connection failed"
            }
        ) { [self] in
            let context = settingsStore.connectionContext()
            try await controller.testConnection(using: context, progress: progressHandler())
            lastConnectionSucceeded = true
            connectionStatusText = "Connected to \(context.host)"
        }
    }

    func refreshProjects() async {
        await runOperation(successMessage: "Project status refreshed.") { [self] in
            let refreshed = try await controller.fetchProjects(
                using: settingsStore.connectionContext(),
                progress: progressHandler()
            )
            projects = refreshed
        }
    }

    func confirmShutdown() async {
        await runOperation(successMessage: "Shutdown request sent.") { [self] in
            try await controller.shutdown(
                using: settingsStore.connectionContext(),
                progress: progressHandler()
            )
        }
    }

    func refreshContainerManagerStatus() async {
        let status = try? await controller.fetchContainerManagerStatus(
            using: settingsStore.connectionContext()
        )
        containerManagerIsRunning = status
    }

    func confirmStopContainerManager() async {
        await runOperation(successMessage: "Container Manager stopped.") { [self] in
            try await controller.stopContainerManager(
                using: settingsStore.connectionContext(),
                progress: progressHandler()
            )
            containerManagerIsRunning = false
        }
    }

    func confirmStartContainerManager() async {
        await runOperation(successMessage: "Container Manager started.") { [self] in
            try await controller.startContainerManager(
                using: settingsStore.connectionContext(),
                progress: progressHandler()
            )
            containerManagerIsRunning = true
        }
    }

    func performBulk(_ action: DockerProjectAction) async {
        let context = settingsStore.connectionContext()
        let rawNames: [String]
        if context.useAutoDiscovery {
            rawNames = projects.map(\.name)
        } else {
            rawNames = context.normalizedProjectNames
        }
        guard !rawNames.isEmpty else {
            present(NASServiceError.invalidConfiguration(
                context.useAutoDiscovery
                    ? "No projects found. Refresh the dashboard first."
                    : "Add at least one Docker project in Settings first."
            ))
            return
        }
        let excluded = Set(
            settingsStore.settings.excludedProjectNames
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .filter { !$0.isEmpty }
        )
        let names = action == .stop && !excluded.isEmpty
            ? rawNames.filter { !excluded.contains($0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) }
            : rawNames

        await runOperation { [self] in
            var succeededProjects: [String] = []
            var failures: [BulkProjectActionReport.Failure] = []

            for name in names {
                do {
                    let updated = try await controller.performProjectAction(
                        action,
                        projectName: name,
                        using: context,
                        progress: progressHandler()
                    )
                    upsert(project: updated)
                    succeededProjects.append(name)
                } catch {
                    failures.append(
                        BulkProjectActionReport.Failure(
                            projectName: name,
                            reason: error.localizedDescription
                        )
                    )
                    appendLog("\(name): \(error.localizedDescription)", level: .error)
                }
            }

            let report = BulkProjectActionReport(
                action: action,
                successes: succeededProjects,
                failures: failures
            )
            activeMessage = report.completionMessage

            if report.hasFailures {
                throw NASServiceError.bulkProjectActionFailed(report.completionMessage)
            }

            appendLog(report.completionMessage, level: .success)
        }
    }

    func toggle(_ project: DockerProject) async {
        let action: DockerProjectAction = project.status == .running ? .stop : .start

        await runOperation(successMessage: "\(project.name) updated.") { [self] in
            let updated = try await controller.performProjectAction(
                action,
                projectName: project.name,
                using: settingsStore.connectionContext(),
                progress: progressHandler()
            )
            upsert(project: updated)
        }
    }

    private func runOperation(
        successMessage: String? = nil,
        failure: (() -> Void)? = nil,
        action: @escaping @MainActor () async throws -> Void
    ) async {
        isBusy = true
        bannerMessage = nil

        do {
            try await action()
            if let successMessage, !successMessage.isEmpty {
                appendLog(successMessage, level: .success)
            }
        } catch {
            failure?()
            present(error)
        }

        isBusy = false
    }

    private func present(_ error: Error) {
        bannerMessage = error.localizedDescription
        appendLog(error.localizedDescription, level: .error)
    }

    private func progressHandler() -> OperationProgressHandler {
        { [weak self] update in
            await self?.apply(update)
        }
    }

    private func apply(_ update: OperationUpdate) {
        activeMessage = update.message
        if update.phase == .completed {
            bannerMessage = nil
        }
        appendLog(update.message, level: update.isError ? .error : .info, timestamp: update.timestamp)
    }

    private func appendLog(
        _ message: String,
        level: ActivityLogEntry.Level,
        timestamp: Date = .now
    ) {
        logs.insert(ActivityLogEntry(timestamp: timestamp, message: message, level: level), at: 0)
    }

    private func upsert(project: DockerProject) {
        if let index = projects.firstIndex(where: { $0.name == project.name }) {
            projects[index] = project
        } else {
            projects.append(project)
            projects.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
    }

    private func syncProjectsWithSettings() {
        let context = settingsStore.connectionContext()
        let actualProjects = projects.filter { !isPlaceholderProject($0) }
        if context.useAutoDiscovery {
            projects = actualProjects.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        } else {
            projects = ProjectCatalog.merge(projects: actualProjects, preferredNames: context.normalizedProjectNames)
        }
    }

    private func isPlaceholderProject(_ project: DockerProject) -> Bool {
        project.id.hasPrefix("placeholder-") || project.id.hasPrefix("missing-")
    }
}

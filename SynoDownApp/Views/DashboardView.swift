import SwiftUI
import SynoCore

private enum PendingConfirmation: Identifiable {
    case shutdown
    case stopContainerManager
    case startContainerManager
    case bulk(DockerProjectAction)

    var id: String {
        switch self {
        case .shutdown:
            "shutdown"
        case .stopContainerManager:
            "stop-container-manager"
        case .startContainerManager:
            "start-container-manager"
        case let .bulk(action):
            "bulk-\(action.rawValue)"
        }
    }
}

struct DashboardView: View {
    @ObservedObject var viewModel: DashboardViewModel
    @State private var pendingConfirmation: PendingConfirmation?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let bannerMessage = viewModel.bannerMessage {
                        Text(bannerMessage)
                            .font(.headline)
                            .foregroundStyle(.red)
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
                            .accessibilityIdentifier("feedback.banner")
                    }

                    connectionCard
                    shutdownCard
                    projectsCard
                    logsPreviewCard
                }
                .padding()
            }
            .navigationTitle("SynoDown")
            .confirmationDialog(
                "Confirm action",
                isPresented: Binding(
                    get: { pendingConfirmation != nil },
                    set: { if !$0 { pendingConfirmation = nil } }
                ),
                presenting: pendingConfirmation
            ) { item in
                switch item {
                case .shutdown:
                    Button("Shutdown NAS", role: .destructive) {
                        Task { await viewModel.confirmShutdown() }
                    }
                case .stopContainerManager:
                    Button("Stop Container Manager", role: .destructive) {
                        Task { await viewModel.confirmStopContainerManager() }
                    }
                case .startContainerManager:
                    Button("Start Container Manager") {
                        Task { await viewModel.confirmStartContainerManager() }
                    }
                case let .bulk(action):
                    Button(
                        action == .stop ? "Stop all projects" : "Start all projects",
                        role: action == .stop ? .destructive : nil
                    ) {
                        Task { await viewModel.performBulk(action) }
                    }
                }
            } message: { item in
                switch item {
                case .shutdown:
                    Text("This will power off the NAS. Make sure no one else is actively using it.")
                case .stopContainerManager:
                    Text("This will stop Synology Container Manager and stop managed container services.")
                case .startContainerManager:
                    Text("This will start Synology Container Manager and resume managed container services.")
                case let .bulk(action):
                    Text(action == .stop ? "This will stop every predefined Docker Compose project." : "This will start every predefined Docker Compose project.")
                }
            }
        }
    }

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Connection", systemImage: "dot.radiowaves.left.and.right")
                .font(.headline)

            Text(viewModel.connectionStatusText)
                .foregroundStyle(viewModel.lastConnectionSucceeded == false ? .red : .secondary)
                .accessibilityIdentifier("connection.status")

            Text(viewModel.activeMessage)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("operation.status")

            Button("Test Connection") {
                Task { await viewModel.testConnection() }
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.isBusy)
            .accessibilityIdentifier("connection.testButton")
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 20))
    }

    private var shutdownCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Shutdown", systemImage: "power")
                .font(.headline)

            Text("Use DSM first, then optional SSH fallback if configured.")
                .foregroundStyle(.secondary)

            Button("Shutdown NAS", role: .destructive) {
                pendingConfirmation = .shutdown
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .disabled(viewModel.isBusy)
            .accessibilityIdentifier("shutdown.button")

            HStack(spacing: 12) {
                let isRunning = viewModel.containerManagerIsRunning
                Button(
                    isRunning == true ? "Stop Container Manager" : "Start Container Manager",
                    role: isRunning == true ? .destructive : nil
                ) {
                    pendingConfirmation = isRunning == true ? .stopContainerManager : .startContainerManager
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isBusy || isRunning == nil)
                .accessibilityIdentifier("containerManager.toggleButton")

                if let isRunning {
                    Text(isRunning ? "Running" : "Stopped")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background((isRunning ? Color.green : Color.orange).opacity(0.18), in: Capsule())
                        .foregroundStyle(isRunning ? Color.green : Color.orange)
                } else {
                    Text("Unknown")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.gray.opacity(0.18), in: Capsule())
                        .foregroundStyle(Color.gray)
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 20))
    }

    private var projectsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Projects", systemImage: "shippingbox")
                    .font(.headline)
                Spacer()
                Button("Refresh") {
                    Task { await viewModel.refreshProjects() }
                }
                .disabled(viewModel.isBusy)
            }

            HStack {
                Button("Start All") {
                    pendingConfirmation = .bulk(.start)
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isBusy)
                .accessibilityIdentifier("projects.startAllButton")

                Button("Stop All", role: .destructive) {
                    pendingConfirmation = .bulk(.stop)
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.isBusy)
                .accessibilityIdentifier("projects.stopAllButton")
            }

            ForEach(viewModel.projects) { project in
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(project.name)
                            .font(.headline)
                        Text(project.lastOperationSummary ?? "No recent operation")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(project.status.displayName)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(statusColor(for: project.status).opacity(0.18), in: Capsule())
                            .foregroundStyle(statusColor(for: project.status))
                            .accessibilityIdentifier("project.\(project.name).status")
                    }

                    Spacer()

                    Button(project.status == .running ? "Stop" : "Start", role: project.status == .running ? .destructive : nil) {
                        Task { await viewModel.toggle(project) }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(project.status == .running ? .red : .blue)
                    .disabled(viewModel.isBusy)
                    .accessibilityIdentifier("project.\(project.name).actionButton")
                }
                .padding(.vertical, 8)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 20))
    }

    private var logsPreviewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Recent activity", systemImage: "text.append")
                .font(.headline)

            ForEach(viewModel.logs.prefix(5)) { entry in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        LogLevelBadge(level: entry.level)
                        Spacer()
                        Text(entry.timestamp.formatted(date: .omitted, time: .standard))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Text(entry.message)
                        .font(.subheadline)
                        .accessibilityIdentifier("log.message.\(entry.message)")
                }
            }

            if viewModel.logs.isEmpty {
                Text("No activity yet.")
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 20))
    }

    private func statusColor(for status: ProjectStatus) -> Color {
        switch status {
        case .running:
            .green
        case .stopped:
            .orange
        case .starting, .stopping:
            .blue
        case .missing, .unknown:
            .gray
        }
    }
}

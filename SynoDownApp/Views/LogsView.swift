import SwiftUI

struct LogsView: View {
    @ObservedObject var viewModel: DashboardViewModel

    var body: some View {
        NavigationStack {
            List(viewModel.logs) { entry in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        LogLevelBadge(level: entry.level)
                        Spacer()
                        Text(entry.timestamp.formatted(date: .numeric, time: .standard))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Text(entry.message)
                        .font(.body)
                }
                .padding(.vertical, 4)
            }
            .navigationTitle("Logs")
        }
    }
}

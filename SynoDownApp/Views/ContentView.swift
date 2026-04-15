import SwiftUI
import SynoCore

struct ContentView: View {
    @ObservedObject private var settingsStore: SettingsStore
    @StateObject private var viewModel: DashboardViewModel

    init(settingsStore: SettingsStore, controller: any NASControlling) {
        self.settingsStore = settingsStore
        _viewModel = StateObject(wrappedValue: DashboardViewModel(settingsStore: settingsStore, controller: controller))
    }

    var body: some View {
        TabView {
            DashboardView(viewModel: viewModel)
                .tabItem {
                    Label("Dashboard", systemImage: "gauge.with.dots.needle.67percent")
                }

            SettingsView(settingsStore: settingsStore, viewModel: viewModel)
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }

            LogsView(viewModel: viewModel)
                .tabItem {
                    Label("Logs", systemImage: "list.bullet.rectangle")
                }
        }
        .task {
            await viewModel.loadInitialState()
        }
    }
}

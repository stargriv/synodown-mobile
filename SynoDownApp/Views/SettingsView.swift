import SwiftUI
import SynoCore

struct SettingsView: View {
    @ObservedObject var settingsStore: SettingsStore
    @ObservedObject var viewModel: DashboardViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("NAS connection") {
                    TextField("Host or IP", text: $settingsStore.settings.host)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("settings.host")

                    TextField("Port", value: $settingsStore.settings.port, format: .number)
                        .keyboardType(.numberPad)

                    Toggle("Use HTTPS", isOn: $settingsStore.settings.useHTTPS)

                    Picker("Certificate validation", selection: $settingsStore.settings.certificateTrust) {
                        ForEach(CertificateTrustMode.allCases, id: \.self) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }

                    TextField("Username", text: $settingsStore.settings.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField("Password", text: $settingsStore.password)
                        .accessibilityIdentifier("settings.password")
                }

                Section {
                    Toggle("Auto-discover projects", isOn: $settingsStore.settings.useAutoDiscovery)
                    if !settingsStore.settings.useAutoDiscovery {
                        ForEach(Array(settingsStore.settings.projectNames.enumerated()), id: \.offset) { index, _ in
                            TextField(
                                "Project name",
                                text: Binding(
                                    get: { settingsStore.settings.projectNames[index] },
                                    set: { settingsStore.updateProjectName(at: index, to: $0) }
                                )
                            )
                        }
                        .onDelete(perform: settingsStore.removeProjectNames)

                        Button("Add Project") {
                            settingsStore.addProjectName()
                        }
                    }
                } header: {
                    Text("Managed projects")
                } footer: {
                    Text(
                        settingsStore.settings.useAutoDiscovery
                            ? "All projects returned by DSM are shown on the dashboard."
                            : "Only these projects are tracked on the dashboard."
                    )
                }

                Section {
                    ForEach(Array(settingsStore.settings.excludedProjectNames.enumerated()), id: \.offset) { index, _ in
                        TextField(
                            "Project name",
                            text: Binding(
                                get: { settingsStore.settings.excludedProjectNames[index] },
                                set: { settingsStore.updateExcludedName(at: index, to: $0) }
                            )
                        )
                    }
                    .onDelete(perform: settingsStore.removeExcludedNames)

                    Button("Add Exclusion") {
                        settingsStore.addExcludedName()
                    }
                } header: {
                    Text("Excluded from Stop All")
                } footer: {
                    Text("These projects are skipped when using Stop All.")
                }

                Section {
                    Button("Save Settings") {
                        viewModel.persistSettings()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .navigationTitle("Settings")
        }
    }
}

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
                    Toggle("Enable SSH fallback", isOn: $settingsStore.settings.useSSHFallback)
                    TextField("SSH port", value: $settingsStore.settings.sshPort, format: .number)
                        .keyboardType(.numberPad)
                    TextField("Gateway URL", text: $settingsStore.settings.sshGatewayURLString)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Gateway API key", text: $settingsStore.gatewayAPIKey)
                } header: {
                    Text("SSH fallback")
                } footer: {
                    Text("SSH fallback uses the optional gateway service included in this repository.")
                }

                Section("Managed projects") {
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

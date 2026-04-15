import Foundation
import SwiftUI
import SynoCore

@MainActor
final class SettingsStore: ObservableObject {
    @Published var settings: AppSettings
    @Published var password: String
    @Published var gatewayAPIKey: String

    private let defaults: UserDefaults
    private let keychainStore: KeychainStore
    private let settingsKey = "synodown.settings"

    init(
        defaults: UserDefaults = .standard,
        keychainStore: KeychainStore
    ) {
        self.defaults = defaults
        self.keychainStore = keychainStore
        self.settings = Self.loadSettings(defaults: defaults)
        self.password = keychainStore.read(service: "SynoDown", account: "nas-password")
        self.gatewayAPIKey = keychainStore.read(service: "SynoDown", account: "ssh-gateway-api-key")
    }

    func save() throws {
        let data = try JSONEncoder().encode(settings)
        defaults.set(data, forKey: settingsKey)
        try keychainStore.write(value: password, service: "SynoDown", account: "nas-password")
        try keychainStore.write(value: gatewayAPIKey, service: "SynoDown", account: "ssh-gateway-api-key")
    }

    func connectionContext() -> NASConnectionContext {
        settings.makeContext(password: password, gatewayAPIKey: gatewayAPIKey)
    }

    func updateProjectName(at index: Int, to value: String) {
        settings.projectNames[index] = value
    }

    func addProjectName() {
        settings.projectNames.append("")
    }

    func removeProjectNames(at offsets: IndexSet) {
        settings.projectNames.remove(atOffsets: offsets)
    }

    private static func loadSettings(defaults: UserDefaults) -> AppSettings {
        guard let data = defaults.data(forKey: "synodown.settings"),
              let settings = try? JSONDecoder().decode(AppSettings.self, from: data)
        else {
            return AppSettings()
        }

        return settings
    }
}

import Foundation
import SwiftUI
import SynoCore

@MainActor
final class SettingsStore: ObservableObject {
    @Published var settings: AppSettings
    @Published var password: String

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
    }

    func save() throws {
        let data = try JSONEncoder().encode(settings)
        defaults.set(data, forKey: settingsKey)
        try keychainStore.write(value: password, service: "SynoDown", account: "nas-password")
    }

    func connectionContext() -> NASConnectionContext {
        settings.makeContext(password: password)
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

    func updateExcludedName(at index: Int, to value: String) {
        settings.excludedProjectNames[index] = value
    }

    func addExcludedName() {
        settings.excludedProjectNames.append("")
    }

    func removeExcludedNames(at offsets: IndexSet) {
        settings.excludedProjectNames.remove(atOffsets: offsets)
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

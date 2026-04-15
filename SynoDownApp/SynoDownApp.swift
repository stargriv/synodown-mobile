import SwiftUI
import SynoCore

@main
struct SynoDownApp: App {
    @StateObject private var settingsStore: SettingsStore
    private let controller: any NASControlling

    init() {
        let keychainStore = KeychainStore()
        let settingsStore = SettingsStore(keychainStore: keychainStore)
        _settingsStore = StateObject(wrappedValue: settingsStore)

        if ProcessInfo.processInfo.arguments.contains("UITEST_MODE") {
            controller = MockNASController()
        } else {
            let transport = RetryingNetworkTransport(
                base: URLSessionTransport(trustedCertificateStore: TrustedCertificateStore())
            )
            let sshExecutor = GatewaySSHExecutor()
            controller = SynologyDSMService(transport: transport, sshExecutor: sshExecutor)
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView(settingsStore: settingsStore, controller: controller)
        }
    }
}

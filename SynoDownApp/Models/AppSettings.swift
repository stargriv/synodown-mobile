import Foundation
import SynoCore

struct AppSettings: Codable, Equatable {
    var host = ""
    var port = 5000
    var useHTTPS = true
    var username = ""
    var useSSHFallback = false
    var sshPort = 22
    var certificateTrust: CertificateTrustMode = .system
    var projectNames = ProjectCatalog.defaultNames
    var sshGatewayURLString = ""

    func makeContext(password: String, gatewayAPIKey: String) -> NASConnectionContext {
        NASConnectionContext(
            host: host,
            port: port,
            useHTTPS: useHTTPS,
            username: username,
            password: password,
            useSSHFallback: useSSHFallback,
            sshPort: sshPort,
            certificateTrust: certificateTrust,
            projectNames: projectNames,
            sshGatewayURL: URL(string: sshGatewayURLString.trimmingCharacters(in: .whitespacesAndNewlines)),
            sshGatewayAPIKey: gatewayAPIKey.isEmpty ? nil : gatewayAPIKey
        )
    }
}

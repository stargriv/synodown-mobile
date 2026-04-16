import Foundation
import SynoCore

struct AppSettings: Codable, Equatable {
    var host = ""
    var port = 5000
    var useHTTPS = true
    var username = ""
    var certificateTrust: CertificateTrustMode = .system
    var projectNames = ProjectCatalog.defaultNames
    var useAutoDiscovery = false
    var excludedProjectNames: [String] = []

    func makeContext(password: String) -> NASConnectionContext {
        NASConnectionContext(
            host: host,
            port: port,
            useHTTPS: useHTTPS,
            username: username,
            password: password,
            certificateTrust: certificateTrust,
            projectNames: projectNames,
            useAutoDiscovery: useAutoDiscovery
        )
    }
}

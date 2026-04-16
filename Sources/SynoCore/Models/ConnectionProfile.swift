import Foundation

public enum CertificateTrustMode: String, Codable, CaseIterable, Sendable {
    case system
    case trustOnFirstUse

    public var displayName: String {
        switch self {
        case .system:
            "System trust"
        case .trustOnFirstUse:
            "Trust on first use"
        }
    }
}

public struct NASConnectionContext: Codable, Equatable, Sendable {
    public var host: String
    public var port: Int
    public var useHTTPS: Bool
    public var username: String
    public var password: String
    public var certificateTrust: CertificateTrustMode
    public var projectNames: [String]
    public var timeoutInterval: TimeInterval
    public var useAutoDiscovery: Bool

    public init(
        host: String = "",
        port: Int = 5000,
        useHTTPS: Bool = true,
        username: String = "",
        password: String = "",
        certificateTrust: CertificateTrustMode = .system,
        projectNames: [String] = ProjectCatalog.defaultNames,
        timeoutInterval: TimeInterval = 30,
        useAutoDiscovery: Bool = false
    ) {
        self.host = host
        self.port = port
        self.useHTTPS = useHTTPS
        self.username = username
        self.password = password
        self.certificateTrust = certificateTrust
        self.projectNames = projectNames
        self.timeoutInterval = timeoutInterval
        self.useAutoDiscovery = useAutoDiscovery
    }

    public var baseURL: URL? {
        var components = URLComponents()
        components.scheme = useHTTPS ? "https" : "http"
        components.host = host.trimmingCharacters(in: .whitespacesAndNewlines)
        components.port = port
        return components.url
    }

    public var normalizedProjectNames: [String] {
        ProjectCatalog.normalizedNames(from: projectNames)
    }
}

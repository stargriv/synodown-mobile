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
    public var useSSHFallback: Bool
    public var sshPort: Int
    public var certificateTrust: CertificateTrustMode
    public var projectNames: [String]
    public var sshGatewayURL: URL?
    public var sshGatewayAPIKey: String?
    public var timeoutInterval: TimeInterval

    public init(
        host: String = "",
        port: Int = 5000,
        useHTTPS: Bool = true,
        username: String = "",
        password: String = "",
        useSSHFallback: Bool = false,
        sshPort: Int = 22,
        certificateTrust: CertificateTrustMode = .system,
        projectNames: [String] = ProjectCatalog.defaultNames,
        sshGatewayURL: URL? = nil,
        sshGatewayAPIKey: String? = nil,
        timeoutInterval: TimeInterval = 30
    ) {
        self.host = host
        self.port = port
        self.useHTTPS = useHTTPS
        self.username = username
        self.password = password
        self.useSSHFallback = useSSHFallback
        self.sshPort = sshPort
        self.certificateTrust = certificateTrust
        self.projectNames = projectNames
        self.sshGatewayURL = sshGatewayURL
        self.sshGatewayAPIKey = sshGatewayAPIKey
        self.timeoutInterval = timeoutInterval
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

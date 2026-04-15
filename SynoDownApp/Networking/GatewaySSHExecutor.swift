import Foundation
import SynoCore

private struct GatewayShutdownRequest: Encodable {
    let host: String
    let port: Int
    let username: String
    let password: String
}

private struct GatewayErrorResponse: Decodable {
    let detail: String
}

final class GatewaySSHExecutor: SSHExecuting, @unchecked Sendable {
    func shutdown(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws {
        guard let gatewayURL = context.sshGatewayURL,
              let apiKey = context.sshGatewayAPIKey,
              !apiKey.isEmpty
        else {
            throw NASServiceError.sshGatewayNotConfigured
        }

        await progress?(OperationUpdate(phase: .sendingCommand, message: "Calling SSH fallback gateway…"))

        var request = URLRequest(url: gatewayURL.appending(path: "/api/v1/ssh/shutdown"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        request.httpBody = try JSONEncoder().encode(
            GatewayShutdownRequest(
                host: context.host,
                port: context.sshPort,
                username: context.username,
                password: context.password
            )
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NASServiceError.sshFallbackFailed("The SSH gateway returned an invalid HTTP response.")
        }

        guard httpResponse.statusCode == 200 else {
            let detail = (try? JSONDecoder().decode(GatewayErrorResponse.self, from: data).detail) ?? "Gateway request failed."
            throw NASServiceError.sshFallbackFailed(detail)
        }
    }
}

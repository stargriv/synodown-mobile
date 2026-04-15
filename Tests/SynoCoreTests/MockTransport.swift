import Foundation
@testable import SynoCore

actor MockTransport: NetworkTransport {
    private(set) var requests: [HTTPRequestData] = []
    private let handler: @Sendable (HTTPRequestData) async throws -> HTTPTransportResponse

    init(handler: @escaping @Sendable (HTTPRequestData) async throws -> HTTPTransportResponse) {
        self.handler = handler
    }

    func send(_ request: HTTPRequestData) async throws -> HTTPTransportResponse {
        requests.append(request)
        return try await handler(request)
    }

    func snapshot() -> [HTTPRequestData] {
        requests
    }
}

actor MockSSHExecutor: SSHExecuting {
    private(set) var invocations = 0

    func shutdown(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws {
        invocations += 1
        await progress?(OperationUpdate(phase: .sendingCommand, message: "Gateway handled SSH shutdown."))
    }
}

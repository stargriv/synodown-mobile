import Foundation
import Testing
@testable import SynoCore

struct RetryingNetworkTransportTests {
    @Test
    func testGetRequestRetriesTransientHTTPFailures() async throws {
        let scenario = RetryScenario(
            responses: [
                .success(.init(statusCode: 503, data: Data())),
                .success(.init(statusCode: 200, data: Data()))
            ]
        )
        let transport = MockTransport { request in
            try await scenario.handle(request: request)
        }
        let retrying = RetryingNetworkTransport(base: transport, sleep: { _ in })

        let response = try await retrying.send(
            HTTPRequestData(url: URL(string: "https://nas.local/webapi/auth.cgi")!, method: .get)
        )

        #expect(response.statusCode == 200)
        #expect(await scenario.callCount() == 2)
    }

    @Test
    func testPostRequestDoesNotRetryByDefault() async throws {
        let scenario = RetryScenario(
            responses: [
                .success(.init(statusCode: 503, data: Data()))
            ]
        )
        let transport = MockTransport { request in
            try await scenario.handle(request: request)
        }
        let retrying = RetryingNetworkTransport(base: transport, sleep: { _ in })

        let response = try await retrying.send(
            HTTPRequestData(url: URL(string: "https://nas.local/webapi/entry.cgi")!, method: .post)
        )

        #expect(response.statusCode == 503)
        #expect(await scenario.callCount() == 1)
    }
}

private actor RetryScenario {
    private var remainingResults: [Result<HTTPTransportResponse, any Error>]
    private var attempts = 0

    init(responses: [Result<HTTPTransportResponse, any Error>]) {
        self.remainingResults = responses
    }

    func handle(request _: HTTPRequestData) throws -> HTTPTransportResponse {
        attempts += 1
        guard !remainingResults.isEmpty else {
            Issue.record("Retry scenario was invoked more times than expected.")
            return .init(statusCode: 500, data: Data())
        }

        return try remainingResults.removeFirst().get()
    }

    func callCount() -> Int {
        attempts
    }
}

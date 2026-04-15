import Foundation

public enum HTTPMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
}

public struct HTTPRequestRetryPolicy: Sendable {
    public static let transientStatusCodes: Set<Int> = [408, 429, 500, 502, 503, 504]
    public static let none = HTTPRequestRetryPolicy(maxAttempts: 1)

    public let maxAttempts: Int
    public let baseDelayMilliseconds: Int
    public let backoffMultiplier: Double
    public let retryableStatusCodes: Set<Int>
    public let retriesNetworkErrors: Bool

    public init(
        maxAttempts: Int = 3,
        baseDelayMilliseconds: Int = 250,
        backoffMultiplier: Double = 2,
        retryableStatusCodes: Set<Int> = Self.transientStatusCodes,
        retriesNetworkErrors: Bool = true
    ) {
        self.maxAttempts = max(1, maxAttempts)
        self.baseDelayMilliseconds = max(0, baseDelayMilliseconds)
        self.backoffMultiplier = max(1, backoffMultiplier)
        self.retryableStatusCodes = retryableStatusCodes
        self.retriesNetworkErrors = retriesNetworkErrors
    }

    public static func `default`(for method: HTTPMethod) -> HTTPRequestRetryPolicy {
        switch method {
        case .get:
            HTTPRequestRetryPolicy()
        case .post:
            .none
        }
    }

    public func shouldRetry(statusCode: Int, attempt: Int) -> Bool {
        attempt < maxAttempts && retryableStatusCodes.contains(statusCode)
    }

    public func shouldRetry(after error: any Error, attempt: Int) -> Bool {
        retriesNetworkErrors && !(error is CancellationError) && attempt < maxAttempts
    }

    public func delay(forAttempt attempt: Int) -> Duration {
        let exponent = max(0, attempt - 1)
        let milliseconds = Int(Double(baseDelayMilliseconds) * pow(backoffMultiplier, Double(exponent)))
        return .milliseconds(milliseconds)
    }
}

public struct HTTPRequestData: Sendable {
    public var url: URL
    public var method: HTTPMethod
    public var headers: [String: String]
    public var body: Data?
    public var timeoutInterval: TimeInterval
    public var certificateTrust: CertificateTrustMode
    public var retryPolicy: HTTPRequestRetryPolicy

    public init(
        url: URL,
        method: HTTPMethod,
        headers: [String: String] = [:],
        body: Data? = nil,
        timeoutInterval: TimeInterval = 30,
        certificateTrust: CertificateTrustMode = .system,
        retryPolicy: HTTPRequestRetryPolicy? = nil
    ) {
        self.url = url
        self.method = method
        self.headers = headers
        self.body = body
        self.timeoutInterval = timeoutInterval
        self.certificateTrust = certificateTrust
        self.retryPolicy = retryPolicy ?? HTTPRequestRetryPolicy.default(for: method)
    }
}

public struct HTTPTransportResponse: Sendable {
    public var statusCode: Int
    public var data: Data

    public init(statusCode: Int, data: Data) {
        self.statusCode = statusCode
        self.data = data
    }
}

public protocol NetworkTransport: Sendable {
    func send(_ request: HTTPRequestData) async throws -> HTTPTransportResponse
}

public struct RetryingNetworkTransport: NetworkTransport {
    private let base: any NetworkTransport
    private let sleep: @Sendable (Duration) async throws -> Void

    public init(
        base: any NetworkTransport,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { duration in
            try await Task.sleep(for: duration)
        }
    ) {
        self.base = base
        self.sleep = sleep
    }

    public func send(_ request: HTTPRequestData) async throws -> HTTPTransportResponse {
        var attempt = 1

        while true {
            do {
                let response = try await base.send(request)
                guard request.retryPolicy.shouldRetry(statusCode: response.statusCode, attempt: attempt) else {
                    return response
                }
            } catch {
                guard request.retryPolicy.shouldRetry(after: error, attempt: attempt) else {
                    throw error
                }
            }

            try await sleep(request.retryPolicy.delay(forAttempt: attempt))
            attempt += 1
        }
    }
}

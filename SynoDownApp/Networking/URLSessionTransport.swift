import CryptoKit
import Foundation
import Security
import SynoCore

final class TrustedCertificateStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let key = "synodown.trusted-certificates"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func fingerprint(for host: String) -> String? {
        (defaults.dictionary(forKey: key) as? [String: String])?[host]
    }

    func store(_ fingerprint: String, for host: String) {
        var values = (defaults.dictionary(forKey: key) as? [String: String]) ?? [:]
        values[host] = fingerprint
        defaults.set(values, forKey: key)
    }
}

private final class RequestDelegate: NSObject, URLSessionDelegate {
    private let mode: CertificateTrustMode
    private let host: String
    private let trustedCertificateStore: TrustedCertificateStore

    init(
        mode: CertificateTrustMode,
        host: String,
        trustedCertificateStore: TrustedCertificateStore
    ) {
        self.mode = mode
        self.host = host
        self.trustedCertificateStore = trustedCertificateStore
    }

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust,
              let certificate = SecTrustGetCertificateAtIndex(trust, 0)
        else {
            completionHandler(.performDefaultHandling, nil)
            return
        }

        switch mode {
        case .system:
            completionHandler(.performDefaultHandling, nil)
        case .trustOnFirstUse:
            let fingerprint = Self.fingerprint(for: certificate)
            if let stored = trustedCertificateStore.fingerprint(for: host) {
                if stored == fingerprint {
                    completionHandler(.useCredential, URLCredential(trust: trust))
                } else {
                    completionHandler(.cancelAuthenticationChallenge, nil)
                }
            } else {
                trustedCertificateStore.store(fingerprint, for: host)
                completionHandler(.useCredential, URLCredential(trust: trust))
            }
        }
    }

    private static func fingerprint(for certificate: SecCertificate) -> String {
        let data = SecCertificateCopyData(certificate) as Data
        return SHA256.hash(data: data).compactMap { String(format: "%02x", $0) }.joined()
    }
}

final class URLSessionTransport: NSObject, NetworkTransport, @unchecked Sendable {
    private let trustedCertificateStore: TrustedCertificateStore

    init(trustedCertificateStore: TrustedCertificateStore) {
        self.trustedCertificateStore = trustedCertificateStore
    }

    func send(_ request: HTTPRequestData) async throws -> HTTPTransportResponse {
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method.rawValue
        urlRequest.httpBody = request.body
        urlRequest.timeoutInterval = request.timeoutInterval
        request.headers.forEach { key, value in
            urlRequest.setValue(value, forHTTPHeaderField: key)
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.waitsForConnectivity = true
        let delegate = RequestDelegate(
            mode: request.certificateTrust,
            host: request.url.host ?? "",
            trustedCertificateStore: trustedCertificateStore
        )
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        let (data, response) = try await session.data(for: urlRequest)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NASServiceError.invalidResponse("The NAS did not return an HTTP response.")
        }

        return HTTPTransportResponse(statusCode: httpResponse.statusCode, data: data)
    }
}

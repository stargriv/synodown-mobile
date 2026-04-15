import Foundation

enum JSONObject {
    static func decode(_ data: Data) throws -> [String: Any] {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NASServiceError.invalidResponse("DSM returned an unexpected payload.")
        }
        return json
    }
}

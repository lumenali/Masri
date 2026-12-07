import Foundation
import Security

struct Connection: Codable {
    var endpoint: String
    var token: String
    var url: URL? {
        guard let u = URL(string: endpoint), let host = u.host,
              u.user == nil, u.password == nil, u.query == nil, u.fragment == nil,
              u.path.isEmpty || u.path == "/" else { return nil }
        return u.scheme == "https" && !host.isEmpty ? u : nil
    }
    var valid: Bool {
        url != nil && (24...128).contains(token.utf8.count) &&
            token.utf8.allSatisfy { (33...126).contains($0) }
    }

    static func load() -> Connection? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "MasriConnection", kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(Connection.self, from: data)
    }
    func save() throws {
        guard valid else { throw URLError(.badURL) }
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "MasriConnection"]
        let encoded = try JSONEncoder().encode(self)
        let updated = SecItemUpdate(query as CFDictionary, [kSecValueData as String: encoded] as CFDictionary)
        if updated == errSecSuccess { return }
        guard updated == errSecItemNotFound else { throw URLError(.cannotWriteToFile) }
        var entry = query
        entry[kSecValueData as String] = encoded
        entry[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard SecItemAdd(entry as CFDictionary, nil) == errSecSuccess else {
            throw URLError(.cannotWriteToFile)
        }
    }
}

protocol Translating {
    func translate(_ text: String, direction: String, connection: Connection) async throws -> String
}

enum TranslationServiceError: Error {
    case unauthorized, quota, unavailable
    var keyboardMessage: String {
        switch self {
        case .unauthorized: return "Check setup token • English kept"
        case .quota: return "Free quota or rate limit reached • English kept • retry later"
        case .unavailable: return "Service unavailable • English kept"
        }
    }
}

final class TranslationClient: Translating {
    private let session: URLSession
    init(session: URLSession? = nil) {
        self.session = session ?? Self.makeSession()
    }
    private static func makeSession() -> URLSession {
        let c = URLSessionConfiguration.ephemeral
        c.urlCache = nil; c.httpCookieStorage = nil; c.urlCredentialStorage = nil
        c.timeoutIntervalForRequest = 25; c.timeoutIntervalForResource = 30
        return URLSession(configuration: c, delegate: NoRedirect(), delegateQueue: nil)
    }
    private final class NoRedirect: NSObject, URLSessionTaskDelegate {
        func urlSession(_ session: URLSession, task: URLSessionTask,
            willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
            completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
    }
    func translate(_ text: String, direction: String, connection: Connection) async throws -> String {
        guard let base = connection.url, connection.valid else { throw URLError(.badURL) }
        var r = URLRequest(url: base.appendingPathComponent("translate"))
        r.httpMethod = "POST"
        r.setValue("Bearer \(connection.token)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try JSONSerialization.data(withJSONObject: ["text": text, "direction": direction])
        let (data, response) = try await session.data(for: r)
        guard let response = response as? HTTPURLResponse else { throw TranslationServiceError.unavailable }
        if response.statusCode == 401 { throw TranslationServiceError.unauthorized }
        if response.statusCode == 429 { throw TranslationServiceError.quota }
        guard response.statusCode == 200, data.count <= 8192,
              let result = try JSONSerialization.jsonObject(with: data) as? [String: String],
              let output = result["text"], !output.isEmpty else { throw URLError(.badServerResponse) }
        return output
    }
}

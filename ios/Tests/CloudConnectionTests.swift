import Foundation
import XCTest

final class TranslationURLProtocol: URLProtocol {
    static var handler: ((URLRequest) -> (Int, Data))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        guard let handler = Self.handler else { return }
        let (status, data) = handler(request)
        let response = HTTPURLResponse(url: request.url!, statusCode: status,
            httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

final class CloudConnectionTests: XCTestCase {
    let connection = Connection(endpoint: "https://masri.example", token: String(repeating: "x", count: 64))
    func client() -> TranslationClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [TranslationURLProtocol.self]
        config.urlCache = nil; config.httpCookieStorage = nil
        return TranslationClient(session: URLSession(configuration: config))
    }
    override func tearDown() { TranslationURLProtocol.handler = nil; super.tearDown() }
    func testOnlyHTTPSOriginsCanReceiveDrafts() {
        XCTAssertTrue(connection.valid)
        for endpoint in ["http://192.168.1.2:8765", "https://masri.example/translate", "https://user:pass@masri.example",
                         "https://masri.example?token=secret", "https://masri.example/#fragment"] {
            XCTAssertFalse(Connection(endpoint: endpoint, token: connection.token).valid)
        }
    }
    func testClientSendsAuthenticatedJSONAndReadsCloudProtocol() async throws {
        TranslationURLProtocol.handler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://masri.example/translate")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer " + self.connection.token)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
            return (200, Data("{\"text\":\"ازيك 😂\"}".utf8))
        }
        let output = try await client().translate("How are you? 😂", direction: "en-arz", connection: connection)
        XCTAssertEqual(output, "ازيك 😂")
    }
    func testQuotaAndAuthenticationErrorsAreReportedWithoutAutomaticRetry() async throws {
        for status in [401, 429] {
            var calls = 0
            TranslationURLProtocol.handler = { _ in calls += 1; return (status, Data("{}".utf8)) }
            do {
                _ = try await client().translate("Hi", direction: "en-arz", connection: connection)
                XCTFail("Expected failure")
            } catch let error as TranslationServiceError {
                XCTAssertEqual(error.keyboardMessage, status == 429
                    ? TranslationServiceError.quota.keyboardMessage : TranslationServiceError.unauthorized.keyboardMessage)
            }
            XCTAssertEqual(calls, 1)
        }
    }
}

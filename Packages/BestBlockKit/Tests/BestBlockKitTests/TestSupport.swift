import Foundation
import Testing
import WebKit
@testable import BestBlockCore
@testable import BestBlockKit

/// Repo's bundled lists, located relative to this file.
let repoFilterLists = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Resources/FilterLists", isDirectory: true)

/// Compiles `json` with WebKit, the same compiler Safari uses. Returns nothing; throws if rejected.
@MainActor
func compileInWebKit(_ json: Data, id: String) async throws {
    let store = WKContentRuleListStore.default()!
    _ = try await store.compileContentRuleList(forIdentifier: "bestblock-test-\(id)",
                                               encodedContentRuleList: String(decoding: json, as: UTF8.self))
    try? await store.removeContentRuleList(forIdentifier: "bestblock-test-\(id)")
}

func parse(_ json: Data) throws -> [[String: Any]] {
    try #require(try JSONSerialization.jsonObject(with: json) as? [[String: Any]])
}

/// Fails every request, like a device with no connection.
final class OfflineServer: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() { client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet)) }
    override func stopLoading() {}
}

/// Serves `body` for every request, so list downloads can be tested offline.
final class StubListServer: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var body = Data()
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.body)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

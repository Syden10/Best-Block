import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

@Suite struct DomainTests {
    @Test(arguments: [
        ("https://www.Example.com/path?q=1", "example.com"),
        ("news.example.co.uk", "news.example.co.uk"),
        ("  EXAMPLE.org.  ", "example.org"),
        ("localhost", "localhost"),
        ("http://localhost:3000/app", "localhost"),
        ("api.localhost:8080", "api.localhost"),
        ("127.0.0.1", "127.0.0.1"),
        ("http://192.168.1.20:5173/", "192.168.1.20"),
    ])
    func normalizes(input: String, expected: String) {
        #expect(Domain.normalize(input) == expected)
    }

    @Test(arguments: ["", "intranet", "not a domain", "exa mple.com", "999.1.1.1", "1.2", "-bad.com"])
    func rejects(input: String) {
        #expect(Domain.normalize(input) == nil)
    }
}

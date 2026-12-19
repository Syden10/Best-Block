import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

@Suite struct ListFileTests {
    @Test func compressedListsRoundTrip() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("bestblock-listfile-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("list.txt")
        let text = Data(String(repeating: "||ads.example^\n", count: 5_000).utf8)

        #expect(ListFile.read(url) == nil)
        try ListFile.write(text, to: url)
        #expect(ListFile.exists(url))
        #expect(ListFile.read(url) == text)
        #expect(try Data(contentsOf: ListFile.compressedURL(url)).count < text.count / 4)
    }

    @Test func plainListsAreStillRead() throws {
        let store = FilterListStore(bundledDirectory: repoFilterLists, languages: nil)
        let own = try #require(store.sources.first { $0.url == nil })
        #expect(!store.text(of: own).isEmpty)
        let thirdParty = try #require(store.sources.first { $0.url != nil })
        #expect(store.text(of: thirdParty).count > 10_000)
    }
}

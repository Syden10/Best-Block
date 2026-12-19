import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

@Suite struct SourceTests {
    @Test func regionalListsFollowPreferredLanguages() {
        let english = FilterListStore(bundledDirectory: repoFilterLists, languages: ["en"])
        let spanish = FilterListStore(bundledDirectory: repoFilterLists, languages: ["es", "en"])
        #expect(!english.sources.contains { $0.file == "adguard-spanish-portuguese.txt" })
        #expect(spanish.sources.contains { $0.file == "adguard-spanish-portuguese.txt" })
        #expect(spanish.sources.count == english.sources.count + 1)
    }
}

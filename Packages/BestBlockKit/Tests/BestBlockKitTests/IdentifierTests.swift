import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

@Suite struct IdentifierTests {
    /// The app reloads each blocker by identifier, so it must match the target's bundle ID, and App
    /// Store validation rejects an extension with more than one component after the app's ID.
    @Test func blockerIdentifiersMatchTheProjectAndPassValidation() throws {
        let project = try String(contentsOf: repoFilterLists.deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("project.yml"), encoding: .utf8)
        for blocker in ContentBlocker.allCases {
            #expect(project.contains("PRODUCT_BUNDLE_IDENTIFIER: \(blocker.identifier) "))
            let suffix = blocker.identifier.dropFirst(BestBlock.bundlePrefix.count)
            #expect(suffix.first == "." && suffix.dropFirst().allSatisfy { $0 != "." })
        }
    }
}

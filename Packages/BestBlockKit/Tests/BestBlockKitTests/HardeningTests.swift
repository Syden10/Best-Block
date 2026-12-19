import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

@Suite struct HardeningTests {
    @Test(arguments: ["١.٢.٣.٤", "1.2.3.٤", "½.1.1.1", "1.2.3.4.", "256.1.1.1"])
    func nonASCIIOrInvalidIPv4IsRejected(host: String) {
        #expect(!Domain.isIPv4(host))
    }

    @Test func exceptionRuleSkipsUnsafeDomains() {
        #expect(RuleAssembler.exceptionRule(domains: []) == nil)
        #expect(RuleAssembler.exceptionRule(domains: [#"bad"]},{"x"#]) == nil)
        let rule = RuleAssembler.exceptionRule(domains: ["ok.com", #"evil"]"#, "Upper.COM"])
        #expect(rule?.contains(#""*ok.com""#) == true)
        #expect(rule?.contains("evil") == false)
        #expect(rule?.contains("Upper") == false)
    }

    @Test func invalidSiteRulesAreDroppedOnLoad() throws {
        let json = #"{"siteRules":[{"domain":"ok.com","disabledCategories":["ads"]},"#
            + #"{"domain":"bad\"],\"x\":[\"","disabledCategories":["ads"]}]}"#
        let state = try JSONDecoder().decode(ProtectionState.self, from: Data(json.utf8))
        #expect(state.siteRules.map(\.domain) == ["ok.com"])
    }

    @Test func overlongDomainsAreRejected() {
        #expect(Domain.normalize(String(repeating: "a", count: 250) + ".com") == nil)
    }
}

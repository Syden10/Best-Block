import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

@Suite struct CookieRulesTests {
    func adapt(_ text: String) -> [String] {
        CookieRules.adapt(text.split(separator: "\n")).map(String.init)
    }

    @Test func keepsServiceBlockedWhereTheListCountsOnAScriptOrStyle() {
        let rules = adapt("""
        ||consent.example^
        ||cmp.example^$third-party
        @@||consent.example^$domain=locked.com|clicked.com|fine.com
        @@||cmp.example/unified/$script,domain=locked.com
        locked.com#$#body { overflow: auto !important; }
        clicked.com#%#//scriptlet('trusted-click-element', '#reject')
        """)
        #expect(rules.contains("@@||consent.example^$domain=fine.com"))
        #expect(!rules.contains { $0.contains("cmp.example/unified") })
        // Blocking the service is enough: no notice to show.
        #expect(!rules.contains { $0.contains("$elemhide") })
    }

    @Test func leavesOtherExceptionsAlone() {
        let exceptions = """
        @@||notblocked.example^$domain=locked.com
        @@||consent.example/stub.js
        @@||consent.example^$domain=~locked.com
        """
        let rules = adapt("||consent.example^\nlocked.com#$#body { overflow: auto; }\n" + exceptions)
        for line in exceptions.split(separator: "\n") { #expect(rules.contains(String(line))) }
    }

    @Test func showsTheNoticeOnSitesThatLock() {
        let rules = adapt("""
        ##.cookie-bar
        b.com,a.com,~sub.a.com#$#body { overflow: auto !important; }
        [$path=/shop]c.com#$?#html { position: static !important; }
        d.*#$#.modal-open { overflow: visible !important; }
        styled.com#$#.header { top: 0 !important; }
        """)
        #expect(rules.suffix(2) == ["@@*$elemhide,domain=a.com|b.com|c.com|d.*",
                                    "@@*$xmlhttprequest,~third-party,domain=a.com|b.com|c.com|d.*"])
        #expect(rules.contains("##.cookie-bar"))
    }

    @Test func dropsHidingRulesShownEverywhere() {
        #expect(adapt("##.bar\n##.other\na.com#@#.other\n#@#.bar") == ["##.other", "a.com#@#.other"])
    }

    @Test func onlyRealExceptionsAreRepeated() {
        let lines: [Substring] = ["##.bar", "||x.com^", "@@||y.com^", "a.com#@#.bar", "@@*$elemhide,domain=a.com",
                                  "@@*$xmlhttprequest,~third-party,domain=a.com"]
        #expect(CookieRules.exceptions(in: lines) == ["@@||y.com^", "a.com#@#.bar"])
    }

    /// Showing a site's cookie notice must not show its ads: the exception comes before them.
    @Test func noticeExceptionComesBeforeAds() {
        let sections = ContentBlocker.ads.sections
        #expect(sections.first == .cookies)
        #expect(RuleSection.cookies.category == .annoyances)
        #expect(RuleSection.cookies.category.siteCategory == RuleSection.ads.category.siteCategory)
    }

    /// Fails if AdGuard changes the format this depends on, or if the exception stops converting
    /// to a single rule.
    @Test func realCookieListConverts() throws {
        let compiler = RuleCompiler(store: FilterListStore(bundledDirectory: repoFilterLists, languages: nil))
        let rules = try parse(Data(compiler.convert(.cookies).safariRulesJSON.utf8))
        let shown = rules.indices.filter { index in
            let trigger = rules[index]["trigger"] as? [String: Any]
            return ((trigger?["if-domain"] as? [String]) ?? []).contains("*teamtailor.com")
                && trigger?["resource-type"] as? [String] == ["document"]
                && (rules[index]["action"] as? [String: Any])?["type"] as? String == "ignore-previous-rules"
        }
        #expect(shown.count == 1)
        let lastHide = rules.lastIndex { ($0["action"] as? [String: Any])?["type"] as? String == "css-display-none" }
        #expect(try #require(shown.first) > #require(lastHide))
        #expect(!rules.contains { (($0["action"] as? [String: Any])?["selector"] as? String)?.contains("common--cookies--alert") ?? false })
    }
}

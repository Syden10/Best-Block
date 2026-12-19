import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

@Suite struct ListValidatorTests {
    @Test func everyBundledListPasses() throws {
        let store = FilterListStore(bundledDirectory: repoFilterLists, languages: nil)
        for source in store.sources {
            let data = try #require(ListFile.read(repoFilterLists.appendingPathComponent(source.file)))
            let problem = ListValidator.problem(with: data, baselines: [data]); #expect(problem == nil, "\(source.file): \(String(describing: problem))")
        }
    }

    @Test(arguments: [
        "*", "|http", "|https://", "||*^", "*$third-party", "*$script,important", "://", "*$document",
        "@@*", "@@|https://$document", "@@*$all", "@@||*^$elemhide",
        "/.*/", "/^https?:\\/\\//", "/./$image",
        "##body", "##html", "##*", "#?#:root", "#$#body { display: none !important; }", "##body *",
        // Whole top-level domains, and hiding every element of a kind.
        "||com^", "@@||com^$document", "||*.net/", "||de^$third-party", "@@||loan^", "||org/*",
        "##div", "##a", "##.ad, p", "#$#img { opacity: 0 }",
    ])
    func broadRulesAreCaught(rule: String) {
        #expect(ListValidator.isBroad(rule[...]))
    }

    @Test(arguments: [
        "||ads.example^", "*$ping,third-party", "*$badfilter", "://$badfilter", "*$popup,domain=foo.com",
        "@@||site.com^$document", "/ads/*$image", "/banner\\d+\\.gif/", "example.com##body", "##body > div#fixedban",
        "#@#body", "##.ad-banner", "$doc,ipaddress=185.100.85.248", "||example.com/#ads",
        "/.*/$permissions=join-ad-interest-group=(),document",
        "||ads.com^", "||*.ads.net^", "||com^$domain=example.org", "example.com##div", "##amp-ad", "##div.ad",
        "##a[href*=\"/ads/\"]", "/ads/*", "||loan^$document", "||com/landers/spin$document", "||transfermarkt.*/image", "||twitter-badges.$third-party",
        "##.consent:not(body,html,:empty)", "##adblocker",
    ])
    func narrowRulesPass(rule: String) {
        #expect(!ListValidator.isBroad(rule[...]))
    }

    func list(rules: Int, exceptions: Int = 0) -> Data {
        let lines = (0..<rules).map { "||r\($0).example^" } + (0..<exceptions).map { "@@||e\($0).example^" }
        return Data((["! Title: test"] + lines).joined(separator: "\n").utf8)
    }

    @Test func suddenChangesAreRejected() {
        let current = list(rules: 10_000, exceptions: 100)
        #expect(ListValidator.problem(with: list(rules: 9_800, exceptions: 110), baselines: [current]) == nil)
        #expect(ListValidator.problem(with: list(rules: 4_000, exceptions: 100), baselines: [current])
                == .ruleCountChanged(from: 10_100, to: 4_100))
        #expect(ListValidator.problem(with: list(rules: 25_000), baselines: [current]) != nil)
        #expect(ListValidator.problem(with: list(rules: 10_000, exceptions: 500), baselines: [current])
                == .exceptionsGrew(from: 100, to: 500))
        // Small lists get absolute slack.
        #expect(ListValidator.problem(with: list(rules: 900), baselines: [list(rules: 100)]) == nil)
    }

    @Test func plausibleNextToEitherBaselineIsEnough() {
        // An old download that no longer matches upstream, and a newer bundled copy that does.
        let staleDownload = list(rules: 2_000)
        let bundled = list(rules: 9_000)
        #expect(ListValidator.problem(with: list(rules: 9_500), baselines: [staleDownload, bundled]) == nil)
        #expect(ListValidator.problem(with: list(rules: 9_500), baselines: [staleDownload]) != nil)
    }

    @Test func nonListsAreRejected() {
        #expect(ListValidator.problem(with: Data("<!DOCTYPE html><html>captive portal".utf8) + list(rules: 10), baselines: [])
                == .notAFilterList)
        #expect(ListValidator.problem(with: Data([0xFF, 0xFE] + Array(repeating: 0x41, count: 100)), baselines: []) == .notAFilterList)
        #expect(ListValidator.problem(with: Data("tiny".utf8), baselines: []) == .notAFilterList)
    }
}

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

@Suite struct StateTests {
    @Test func localHostsAndIPsMatchExactly() {
        var state = ProtectionState()
        state.setSiteRule(domain: "localhost", disabledCategories: [.ads])
        state.setSiteRule(domain: "10.0.0.5", disabledCategories: [.ads])
        #expect(!state.isActive(.ads, onHost: "localhost"))
        #expect(!state.isActive(.ads, onHost: "app.localhost"))
        #expect(!state.isActive(.ads, onHost: "10.0.0.5"))
        #expect(state.isActive(.ads, onHost: "20.10.0.5"))
    }

    @Test func siteRuleCoversSubdomains() {
        var state = ProtectionState()
        state.setSiteRule(domain: "example.com", disabledCategories: [.ads])
        #expect(!state.isActive(.ads, onHost: "www.news.example.com"))
        #expect(!state.isActive(.annoyances, onHost: "example.com"), "annoyances follow the site's ads switch")
        #expect(state.isActive(.privacy, onHost: "www.news.example.com"))
        #expect(state.isActive(.ads, onHost: "example.org"))
        state.setSiteRule(domain: "example.com", disabledCategories: [])
        #expect(state.siteRules.isEmpty)
    }

    @Test func masterSwitchDisablesEverything() {
        var state = ProtectionState()
        state.isEnabled = false
        #expect(FilterCategory.allCases.allSatisfy { !state.isActive($0, onHost: nil) })
    }

    @Test func oldSettingsSurviveDecoding() throws {
        let old = #"{"isEnabled":true,"disabledCategories":["advanced","annoyances"],"autoUpdateFilters":false,"#
            + #""siteRules":[{"domain":"a.com","disabledCategories":["ads","advanced","annoyances"]}]}"#
        let state = try JSONDecoder().decode(ProtectionState.self, from: Data(old.utf8))
        #expect(state.disabledCategories == [.annoyances])
        #expect(state.autoUpdateFilters == false)
        #expect(state.siteRules.first?.disabledCategories == [.ads])
    }
}

@Suite struct OptimizerTests {
    func optimize(_ text: String, alreadyBlocked: Set<Substring> = []) -> [String] {
        RuleOptimizer.optimize(text.split(separator: "\n"), alreadyBlocked: alreadyBlocked).map(String.init)
    }

    @Test func dropsRulesCoveredByADomainBlock() {
        let rules = optimize("""
        ! comment
        ||tracker.com^
        ||tracker.com^
        ||cdn.tracker.com^
        ||tracker.com^$third-party
        ||tracker.com/pixel.gif
        ||api.tracker.com/collect$xhr,3p
        """)
        #expect(rules == ["||tracker.com^"])
    }

    @Test func keepsRulesThatChangeBehavior() {
        let rules = optimize("""
        ||tracker.com^
        ||tracker.com^$important
        ||tracker.com/x$redirect=noopjs
        ||tracker.com^$document
        ||tracker.com^$domain=example.com
        @@||tracker.com/allowed.js
        tracker.com##.banner
        ||tracker.com.evil.net^
        ||other.com/tracker.com^
        """)
        #expect(rules.count == 9)
    }

    @Test func normalizesAllOption() {
        #expect(optimize("||bad.com^$all\n||bad.com^") == ["||bad.com^"])
        #expect(optimize("||bad.com/x.exe^$all") == ["||bad.com/x.exe"])
        #expect(optimize("||bad.com/*.exe^$all") == ["||bad.com/*.exe^$all"])
    }

    @Test func skipsWhatAnotherSectionBlocks() {
        let rules = optimize("||a.com^\n||sub.b.com^\n||c.com/x", alreadyBlocked: ["a.com", "b.com"])
        #expect(rules == ["||c.com/x"])
    }

    @Test func neverTreatsATLDAsCovering() {
        #expect(optimize("||com^\n||example.com^") == ["||com^", "||example.com^"])
    }
}

/// Tests that write to the shared container. Serialized: they share `containerOverride`.
@Suite(.serialized) struct ContainerTests {
    init() {
        BestBlock.containerOverride = FileManager.default.temporaryDirectory
            .appendingPathComponent("bestblock-tests-\(UUID().uuidString)", isDirectory: true)
    }

    func write(_ section: RuleSection, _ urlFilter: String) throws {
        let json = #"[{"trigger":{"url-filter":"\#(urlFilter)"},"action":{"type":"block"}}]"#
        try Data(json.utf8).write(to: section.rulesURL)
    }

    @Test @MainActor func exceptionsFollowTheirSection() async throws {
        try write(.trackersExtra, "tracker.example")
        try write(.malware, "malware.example")
        var state = ProtectionState()
        state.setSiteRule(domain: "news.org", disabledCategories: [.privacy])

        let json = RuleAssembler.activeJSON(for: .security, state: state)
        let rules = try parse(json)
        // tracker rule, privacy exception for news.org, malware rule: malware stays blocked on news.org.
        #expect(rules.count == 3)
        #expect((rules[1]["trigger"] as? [String: Any])?["if-domain"] as? [String] == ["*news.org"])
        #expect((rules[2]["trigger"] as? [String: Any])?["url-filter"] as? String == "malware.example")
        try await compileInWebKit(json, id: "sections")
    }

    @Test func adsAndAnnoyancesShareOneSiteException() throws {
        try write(.ads, "ad.example")
        try write(.annoyances, "popup.example")
        var state = ProtectionState()
        state.setSiteRule(domain: "a.com", disabledCategories: [.ads])
        let rules = try parse(RuleAssembler.activeJSON(for: .ads, state: state))
        #expect(rules.count == 3)
        #expect((rules[2]["action"] as? [String: Any])?["type"] as? String == "ignore-previous-rules")
    }

    @Test func disabledCategoriesAreLeftOut() throws {
        try write(.trackersExtra, "tracker.example")
        try write(.malware, "malware.example")
        var state = ProtectionState()
        state.setCategory(.privacy, enabled: false)
        #expect(try parse(RuleAssembler.activeJSON(for: .security, state: state)).count == 1)
        state.setCategory(.security, enabled: false)
        #expect(RuleAssembler.activeJSON(for: .security, state: state) == Data(RuleAssembler.noOpRulesJSON.utf8))
    }

    @Test @MainActor func localExceptionsCompile() async throws {
        try write(.ads, "ad.example")
        var state = ProtectionState()
        state.setSiteRule(domain: "localhost", disabledCategories: [.ads])
        state.setSiteRule(domain: "127.0.0.1", disabledCategories: [.ads])
        try await compileInWebKit(RuleAssembler.activeJSON(for: .ads, state: state), id: "local")
    }

    @Test @MainActor func noOpCompiles() async throws {
        try await compileInWebKit(Data(RuleAssembler.noOpRulesJSON.utf8), id: "noop")
    }

    /// A tampered download is rejected and the copy in use stays.
    @Test func tamperedDownloadKeepsCurrentList() async throws {
        let bundled = FileManager.default.temporaryDirectory.appendingPathComponent("bestblock-bundle-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: bundled, withIntermediateDirectories: true)
        try "ads\tlist.txt\thttps://lists.invalid/list.txt\n".write(to: bundled.appendingPathComponent("sources.tsv"), atomically: true, encoding: .utf8)
        let good = (0..<2_000).map { "||ad\($0).example^" }.joined(separator: "\n")
        try ListFile.write(Data(good.utf8), to: bundled.appendingPathComponent("list.txt"))
        let store = FilterListStore(bundledDirectory: bundled, languages: nil)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubListServer.self]
        let session = URLSession(configuration: config)

        StubListServer.body = Data((good + "\n@@*$document").utf8)
        #expect(await store.update(session: session).changed.isEmpty)
        #expect(store.text(of: store.sources[0]) == good)

        StubListServer.body = Data((good + "\n||ad-new.example^").utf8)
        #expect(await store.update(session: session).changed == [.ads])
        #expect(store.text(of: store.sources[0]).hasSuffix("ad-new.example^"))
    }

    /// Offline, nothing counts as checked, so the daily update retries instead of waiting a day.
    @Test func offlineUpdateReachesNoServer() async throws {
        let store = try stubStore()
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [OfflineServer.self]
        let result = await store.update(session: URLSession(configuration: config))
        #expect(result == .init(changed: [], reachedServer: false))

        config.protocolClasses = [StubListServer.self]
        StubListServer.body = try #require(ListFile.read(store.bundledDirectory.appendingPathComponent("list.txt")))
        #expect(await store.update(session: URLSession(configuration: config)).reachedServer)
    }

    /// A compile stopped after a download (iOS ended the background task) is redone next time,
    /// even though the server now says "not modified".
    @Test func newListsMakeTheirSectionStale() throws {
        let store = try stubStore()
        let compiler = RuleCompiler(store: store)
        #expect(compiler.staleSections().contains(.ads)) // never compiled

        try write(.ads, "ad.example")
        var stats = CompileStats()
        for section in RuleSection.allCases {
            try write(section, "\(section).example")
            stats.inputs[section.rawValue] = store.fingerprint(of: section)
        }
        stats.save()
        #expect(compiler.staleSections().isEmpty)

        try ListFile.write(Data("||ad-new.example^".utf8), to: store.downloadDirectory.appendingPathComponent("list.txt"))
        #expect(compiler.staleSections() == [.ads])
    }

    /// What `apply` streams to disk is exactly what `activeJSON` builds in memory.
    @Test func streamedOutputMatches() throws {
        try write(.ads, "ad.example")
        try write(.annoyances, "popup.example")
        var state = ProtectionState()
        state.setSiteRule(domain: "a.com", disabledCategories: [.ads])
        for state in [state, { var off = state; off.setCategory(.ads, enabled: false); off.setCategory(.annoyances, enabled: false); return off }()] {
            try RuleAssembler.writeActiveJSON(for: .ads, state: state)
            #expect(try Data(contentsOf: ContentBlocker.ads.activeRulesURL) == RuleAssembler.activeJSON(for: .ads, state: state))
        }
    }

    /// A reload Safari refused, or never got because iOS suspended the app, is retried next time;
    /// blockers Safari took aren't reloaded again.
    @Test func refusedReloadIsRetried() async throws {
        try write(.ads, "ad.example")
        let refused = await RuleAssembler.apply { $0 != .privacy }
        #expect(Set(refused) == [.ads, .security])

        let retried = await RuleAssembler.apply { _ in true }
        #expect(retried == [.privacy])
        #expect(await RuleAssembler.apply { _ in true }.isEmpty)
    }

    /// The app says when Safari has the rules: one step per blocker Safari took, so a refused one
    /// leaves the count short of the total, and nothing when there's nothing to reload.
    @Test func applyReportsLoadingProgress() async throws {
        try write(.ads, "ad.example")
        let steps = Steps()
        await RuleAssembler.apply(progress: { await steps.add($0) }) { $0 != .privacy }
        #expect(await steps.all == (0...2).map { .loading(done: $0, of: 3) })

        let again = Steps()
        await RuleAssembler.apply(progress: { await again.add($0) }) { _ in true }
        #expect(await again.all == [.loading(done: 0, of: 1), .loading(done: 1, of: 1)])


        let none = Steps()
        await RuleAssembler.apply(progress: { await none.add($0) }) { _ in true }
        #expect(await none.all.isEmpty)
        let refused = Steps()
        try write(.malware, "malware.example")
        await RuleAssembler.apply(progress: { await refused.add($0) }) { _ in false }
        #expect(await refused.all == [.loading(done: 0, of: 1)])
    }

    /// A big list takes Safari seconds to compile after it answers the reload; a tiny one, such as
    /// protection off, is ready at once and gets no countdown.
    @Test func compileTimeFollowsSize() {
        #expect(RulesProgress.compileSeconds(bytes: 17_000_000) == 5)
        #expect(RulesProgress.compileSeconds(bytes: 1_000) < RulesProgress.minimumCountdown)
    }

    @Test func bigListsReportCompiling() async throws {
        let rule = #"{"trigger":{"url-filter":"ad\#(String(repeating: "x", count: 200))"},"action":{"type":"block"}}"#
        try Data(("[" + Array(repeating: rule, count: 20_000).joined(separator: ",") + "]").utf8).write(to: RuleSection.ads.rulesURL)
        let steps = Steps()
        await RuleAssembler.apply(progress: { await steps.add($0) }) { _ in true }
        guard case let .compiling(seconds) = await steps.all.last else { Issue.record("no countdown"); return }
        #expect(seconds > 1)
    }

    actor Steps {
        var all: [RulesProgress] = []
        func add(_ step: RulesProgress) { all.append(step) }
    }

    func stubStore() throws -> FilterListStore {
        let bundled = FileManager.default.temporaryDirectory.appendingPathComponent("bestblock-bundle-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: bundled, withIntermediateDirectories: true)
        try "ads\tlist.txt\thttps://lists.invalid/list.txt\n".write(to: bundled.appendingPathComponent("sources.tsv"), atomically: true, encoding: .utf8)
        let good = (0..<2_000).map { "||ad\($0).example^" }.joined(separator: "\n")
        try ListFile.write(Data(good.utf8), to: bundled.appendingPathComponent("list.txt"))
        return FilterListStore(bundledDirectory: bundled, languages: nil)
    }

    /// Converts the real bundled lists (~10 s): every blocker must fit Safari's limit with
    /// nothing dropped, and WebKit must accept it with per-site exceptions in place.
    @Test @MainActor func realListsFitAndCompile() async throws {
        // All regional lists included: the limit must hold for every language.
        let compiler = RuleCompiler(store: FilterListStore(bundledDirectory: repoFilterLists, languages: nil))
        var counts: [RuleSection: Int] = [:]
        for section in RuleSection.allCases {
            #expect(!compiler.store.sources(for: section).isEmpty, "\(section) has no lists")
            counts[section] = compiler.compileSection(section)
            #expect(counts[section]! > 100)
        }

        var state = ProtectionState()
        state.setSiteRule(domain: "example.com", disabledCategories: Set(FilterCategory.siteCategories))
        for blocker in ContentBlocker.allCases {
            let total = blocker.sections.reduce(0) { $0 + counts[$1]! }
            #expect(total <= RuleCompiler.rulesPerBlocker, "\(blocker) has \(total) rules")
            try await compileInWebKit(RuleAssembler.activeJSON(for: blocker, state: state), id: blocker.rawValue)
        }

        // For Scripts/score-test-sites.swift: BESTBLOCK_DUMP_DIR=<dir> swift test --filter realLists
        if let dir = ProcessInfo.processInfo.environment["BESTBLOCK_DUMP_DIR"] {
            for blocker in ContentBlocker.allCases {
                try RuleAssembler.activeJSON(for: blocker, state: ProtectionState())
                    .write(to: URL(fileURLWithPath: dir).appendingPathComponent("active-\(blocker.rawValue).json"))
            }
        }
    }
}

@Suite struct SourceTests {
    @Test func regionalListsFollowPreferredLanguages() {
        let english = FilterListStore(bundledDirectory: repoFilterLists, languages: ["en"])
        let spanish = FilterListStore(bundledDirectory: repoFilterLists, languages: ["es", "en"])
        #expect(!english.sources.contains { $0.file == "adguard-spanish-portuguese.txt" })
        #expect(spanish.sources.contains { $0.file == "adguard-spanish-portuguese.txt" })
        #expect(spanish.sources.count == english.sources.count + 1)
    }
}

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

@Suite struct ValidationTests {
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
}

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

/// Fails every request, like a device with no connection.
final class OfflineServer: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() { client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet)) }
    override func stopLoading() {}
}

@Suite struct ConcurrencyTests {
    /// Work submitted to a gate runs one at a time, in order, even when it suspends.
    @Test func gateRunsInOrderWithoutOverlap() async {
        let gate = SerialGate()
        let log = Log()
        await withTaskGroup(of: Void.self) { group in
            for index in 0..<5 {
                group.addTask {
                    await gate.run {
                        await log.append("start \(index)")
                        try? await Task.sleep(for: .milliseconds(5))
                        await log.append("end \(index)")
                    }
                }
                try? await Task.sleep(for: .milliseconds(1)) // submit in order
            }
        }
        let entries = await log.entries
        #expect(entries == (0..<5).flatMap { ["start \($0)", "end \($0)"] })
    }

    actor Log {
        var entries: [String] = []
        func append(_ entry: String) { entries.append(entry) }
    }

    @Test func statsFromOlderVersionsKeepTheirCounts() throws {
        let stats = try JSONDecoder().decode(CompileStats.self, from: Data(#"{"sectionRules":{"ads":5}}"#.utf8))
        #expect(stats.sectionRules == ["ads": 5])
        #expect(stats.inputs.isEmpty)
    }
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

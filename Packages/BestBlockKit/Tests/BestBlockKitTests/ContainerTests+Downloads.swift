import Foundation
import Testing
@testable import BestBlockCore
@testable import BestBlockKit

/// Downloading lists: what is kept, rejected, or marks a section for recompiling.
extension ContainerTests {
    /// A tampered download is rejected and the copy in use stays.
    @Test func tamperedDownloadKeepsCurrentList() async throws {
        let store = try stubStore()
        let good = store.text(of: store.sources[0])
        let session = stubSession()

        StubListServer.body = Data((good + "\n@@*$document").utf8)
        #expect(await store.update(session: session).changed.isEmpty)
        #expect(store.text(of: store.sources[0]) == good)

        StubListServer.body = Data((good + "\n||ad-new.example^").utf8)
        #expect(await store.update(session: session).changed == [.ads])
        #expect(store.text(of: store.sources[0]).hasSuffix("ad-new.example^"))
    }

    /// A server that sends far more than any list is cut off: the app never holds it in memory,
    /// and the copy in use stays.
    @Test func oversizedDownloadKeepsCurrentList() async throws {
        let store = try stubStore()
        let good = store.text(of: store.sources[0])
        StubListServer.body = Data(repeating: UInt8(ascii: "a"), count: ListValidator.maxListSize + 1)
        let result = await store.update(session: stubSession())
        #expect(result == .init(changed: [], reachedServer: true))
        #expect(store.text(of: store.sources[0]) == good)
    }

    /// Offline, nothing counts as checked, so the daily update retries instead of waiting a day.
    @Test func offlineUpdateReachesNoServer() async throws {
        let store = try stubStore()
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [OfflineServer.self]
        let result = await store.update(session: URLSession(configuration: config))
        #expect(result == .init(changed: [], reachedServer: false))

        StubListServer.body = try #require(ListFile.read(store.bundledDirectory.appendingPathComponent("list.txt")))
        #expect(await store.update(session: stubSession()).reachedServer)
    }

    /// The app shows "Checking for new filters" between these two, so the second has to come
    /// however the download went, or the message would never go away.
    @Test func updateReportsChecking() async throws {
        let store = try stubStore()
        let offline = URLSessionConfiguration.ephemeral
        offline.protocolClasses = [OfflineServer.self]
        StubListServer.body = Data("not a filter list".utf8)
        for session in [stubSession(), URLSession(configuration: offline)] {
            let steps = Steps()
            _ = await store.update(session: session) { await steps.add($0) }
            #expect(await steps.all == [.checking, .checked])
        }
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

    /// A session whose every request is answered by `StubListServer`.
    func stubSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubListServer.self]
        return URLSession(configuration: config)
    }
}

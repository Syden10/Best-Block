import BestBlockCore
import Foundation
import OSLog

/// Bundled baseline lists + downloaded updates (preferred when present).
public struct FilterListStore: Sendable {
    /// Folder with the lists that ship in the app (Resources/FilterLists).
    public let bundledDirectory: URL
    public let sources: [FilterSource]

    var downloadDirectory: URL { BestBlock.directory("lists") }
    private var etagsURL: URL { downloadDirectory.appendingPathComponent("etags.json") }

    /// - Parameter languages: language codes to include regional lists for; nil = all of them.
    public init(bundledDirectory: URL, languages: Set<String>? = FilterListStore.preferredLanguages) {
        self.bundledDirectory = bundledDirectory
        let tsv = (try? String(contentsOf: bundledDirectory.appendingPathComponent("sources.tsv"), encoding: .utf8)) ?? ""
        self.sources = FilterSource.parse(tsv).filter { source in
            guard let languages, !source.languages.isEmpty else { return true }
            return !source.languages.isDisjoint(with: languages)
        }
    }

    /// Language codes of the user's preferred languages ("es-AR" → "es").
    public static var preferredLanguages: Set<String> {
        Set(Locale.preferredLanguages.compactMap { Locale(identifier: $0).language.languageCode?.identifier })
    }

    /// The app's bundled lists.
    public static var main: FilterListStore {
        FilterListStore(bundledDirectory: Bundle.main.resourceURL!.appendingPathComponent("FilterLists", isDirectory: true))
    }

    public func sources(for section: RuleSection) -> [FilterSource] {
        sources.filter { $0.section == section }
    }

    /// Latest available text of a list: downloaded copy if any, else the bundled one.
    public func text(of source: FilterSource) -> String {
        let downloaded = downloadDirectory.appendingPathComponent(source.file)
        for url in [downloaded, bundledDirectory.appendingPathComponent(source.file)] {
            if let data = ListFile.read(url), let text = String(data: data, encoding: .utf8) { return text }
        }
        return ""
    }

    /// What a round of downloads did.
    public struct UpdateResult: Sendable, Equatable {
        /// Sections with a list that changed and passed validation.
        public var changed: Set<RuleSection> = []
        /// At least one server answered (with a list or "not modified"). False when offline.
        public var reachedServer = false
    }

    /// Downloads every remote list, using ETags so unchanged lists cost almost nothing.
    public func update(session: URLSession = FilterListStore.session,
                       progress: RulesProgressHandler? = nil) async -> UpdateResult {
        await progress?(.checking)
        var etags = (try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: etagsURL))) ?? [:]
        var result = UpdateResult()

        await withTaskGroup(of: (FilterSource, etag: String?, changed: Bool, reached: Bool).self) { group in
            for source in sources {
                guard let url = source.url else { continue }
                let previousETag = etags[source.file]
                let destination = downloadDirectory.appendingPathComponent(source.file)
                let bundled = bundledDirectory.appendingPathComponent(source.file)
                group.addTask {
                    var request = URLRequest(url: url, timeoutInterval: 60)
                    if let previousETag, ListFile.exists(destination) {
                        request.setValue(previousETag, forHTTPHeaderField: "If-None-Match")
                    }
                    let download: Download
                    do { download = try await Self.download(request, session: session) } catch {
                        return (source, previousETag, false, false)
                    }
                    let http = download.response
                    guard http.statusCode == 200 else { return (source, previousETag, false, http.statusCode == 304) }
                    guard let data = download.body else {
                        Self.log.error("Rejected \(source.file, privacy: .public): over \(ListValidator.maxListSize) bytes")
                        return (source, previousETag, false, true)
                    }
                    let etag = http.value(forHTTPHeaderField: "ETag")
                    let current = ListFile.read(destination)
                    guard current != data else { return (source, etag, false, true) }
                    // Keep the copy in use if the new one looks broken or tampered with.
                    let baselines = [current, ListFile.read(bundled)].compactMap { $0 }
                    if let problem = ListValidator.problem(with: data, baselines: baselines) {
                        Self.log.error("Rejected \(source.file, privacy: .public): \(problem.description, privacy: .public)")
                        return (source, previousETag, false, true)
                    }
                    do { try ListFile.write(data, to: destination) } catch { return (source, previousETag, false, true) }
                    return (source, etag, true, true)
                }
            }
            for await outcome in group {
                etags[outcome.0.file] = outcome.etag
                if outcome.changed { result.changed.insert(outcome.0.section) }
                if outcome.reached { result.reachedServer = true }
            }
        }

        if let data = try? JSONEncoder().encode(etags) { try? data.write(to: etagsURL, options: .atomic) }
        await progress?(.checked)
        return result
    }

    private struct Download {
        var response: HTTPURLResponse
        /// The list, or nil when the status isn't 200 or the body was over `ListValidator.maxListSize`.
        var body: Data?
    }

    /// Fetches `request`, reading at most `ListValidator.maxListSize` bytes of the body: a list
    /// server that sent gigabytes (hacked, or a broken mirror) would otherwise fill the app's
    /// memory before the size could be checked, and iOS ends an app that uses too much.
    private static func download(_ request: URLRequest, session: URLSession) async throws -> Download {
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        let limit = ListValidator.maxListSize
        guard http.statusCode == 200, http.expectedContentLength <= limit else {
            bytes.task.cancel()
            return Download(response: http, body: nil)
        }
        var body = Data(capacity: max(0, Int(http.expectedContentLength)))
        // Bytes arrive one at a time; appending them to `body` in chunks keeps that cheap.
        let chunkSize = 64 * 1024
        var chunk = [UInt8]()
        chunk.reserveCapacity(chunkSize)
        for try await byte in bytes {
            chunk.append(byte)
            guard chunk.count == chunkSize else { continue }
            body.append(contentsOf: chunk)
            chunk.removeAll(keepingCapacity: true)
            if body.count > limit {
                bytes.task.cancel()
                return Download(response: http, body: nil)
            }
        }
        body.append(contentsOf: chunk)
        return Download(response: http, body: body.count <= limit ? body : nil)
    }

    /// Identifies the list files a section compiles from right now (downloaded and bundled copies,
    /// by size and date). If it differs from what the last compile recorded, the section is stale:
    /// a compile was interrupted after a download, or an app update shipped new lists.
    public func fingerprint(of section: RuleSection) -> String {
        sources(for: section).map { source in
            let files = [downloadDirectory, bundledDirectory].flatMap { directory in
                let plain = directory.appendingPathComponent(source.file)
                return [ListFile.compressedURL(plain), plain]
            }
            let stamps = files.compactMap { url -> String? in
                guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]),
                      let size = values.fileSize else { return nil }
                return "\(size)@\(values.contentModificationDate?.timeIntervalSince1970 ?? 0)"
            }
            return "\(source.file)=\(stamps.joined(separator: "+"))"
        }.joined(separator: ";")
    }

    /// Deletes downloaded lists that are no longer in `sources.tsv`, and compresses plain
    /// downloads left by versions before lists were stored compressed.
    public func removeObsoleteLists() {
        for source in sources {
            let plain = downloadDirectory.appendingPathComponent(source.file)
            if !ListFile.exists(plain), let data = try? Data(contentsOf: plain) { try? ListFile.write(data, to: plain) }
        }
        let keep = Set(sources.map { ListFile.compressedURL(downloadDirectory.appendingPathComponent($0.file)).lastPathComponent }
            + [etagsURL.lastPathComponent])
        let fm = FileManager.default
        for url in (try? fm.contentsOfDirectory(at: downloadDirectory, includingPropertiesForKeys: nil)) ?? []
        where !keep.contains(url.lastPathComponent) {
            try? fm.removeItem(at: url)
        }
    }

    /// No cookies, cache or credentials: list downloads carry nothing that identifies the user.
    public static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCache = nil
        config.urlCredentialStorage = nil
        config.httpAdditionalHeaders = ["User-Agent": "BestBlock"]
        config.waitsForConnectivity = false
        // Updates run one at a time (`FilterUpdater`): a server that trickles bytes must not hold
        // the queue for the default of 7 days. The largest list takes seconds on a slow network.
        config.timeoutIntervalForResource = 180
        return URLSession(configuration: config)
    }()

    private static let log = Logger(subsystem: BestBlock.bundlePrefix, category: "FilterListStore")
}

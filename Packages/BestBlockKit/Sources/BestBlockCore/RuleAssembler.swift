import Foundation

/// Builds the JSON each content blocker serves from the compiled sections and the user's
/// settings, and asks Safari to reload only the blockers whose output changed.
///
/// A blocker's output is its enabled sections in order. After each run of sections that
/// share a per-site category comes one `ignore-previous-rules` rule for the sites where
/// that category is off: it cancels every earlier rule of the blocker on those sites,
/// so later sections stay active. No JSON is parsed: sections are copied as bytes, which
/// keeps this fast enough to run from the toolbar popup's native handler.
public enum RuleAssembler {
    /// Safari refuses an empty rule list, so a blocker with nothing to do serves this rule.
    public static let noOpRulesJSON =
        #"[{"trigger":{"url-filter":".*","if-domain":["*bestblock.invalid"]},"action":{"type":"ignore-previous-rules"}}]"#

    /// Switches off every earlier rule of the same blocker on `domains` and their subdomains.
    /// Domains are spliced into JSON as text, so anything not in normalized form (only
    /// `a-z 0-9 . -`) is left out: settings are validated on load, this is the last line.
    public static func exceptionRule(domains: [String]) -> String? {
        let safe = domains.filter(Domain.isNormalized)
        guard !safe.isEmpty else { return nil }
        let list = safe.map { "\"*\($0)\"" }.joined(separator: ",")
        return #"{"trigger":{"url-filter":".*","if-domain":[\#(list)]},"action":{"type":"ignore-previous-rules"}}"#
    }

    /// The JSON `blocker` should serve for `state`, in memory. `apply` streams it to disk instead.
    public static func activeJSON(for blocker: ContentBlocker, state: ProtectionState) -> Data {
        var output = Data()
        assemble(blocker, state: state) { output.append($0) }
        return output
    }

    /// Emits `blocker`'s JSON in pieces. Sections are memory-mapped and passed on as slices, so
    /// writing them to a file never holds a whole blocker (tens of MB) in memory: the toolbar
    /// popup's extension runs this, and extensions have tight memory limits.
    static func assemble(_ blocker: ContentBlocker, state: ProtectionState, emit: (Data) -> Void) {
        let sections = blocker.sections.filter { state.isCategoryEnabled($0.category) }
        var isEmpty = true

        func append(_ bytes: Data) {
            emit(Data(isEmpty ? "[".utf8 : ",".utf8))
            emit(bytes)
            isEmpty = false
        }

        for (index, section) in sections.enumerated() {
            if let data = try? Data(contentsOf: section.rulesURL, options: .mappedIfSafe),
               let body = arrayBody(data) {
                append(body)
            }
            // Exceptions go after the last section of a per-site category.
            let site = section.category.siteCategory
            let nextSite = sections.dropFirst(index + 1).first?.category.siteCategory
            guard !isEmpty, nextSite != site else { continue }
            let domains = state.exceptionDomains(for: site)
            if let rule = exceptionRule(domains: domains) { append(Data(rule.utf8)) }
        }

        emit(Data(isEmpty ? noOpRulesJSON.utf8 : "]".utf8))
    }

    /// Writes `blocker`'s JSON to its `activeRulesURL`, atomically: Safari may read it at any time.
    static func writeActiveJSON(for blocker: ContentBlocker, state: ProtectionState) throws {
        let staging = BestBlock.directory("staging").appendingPathComponent("\(UUID().uuidString).json")
        guard FileManager.default.createFile(atPath: staging.path, contents: nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        defer { try? FileManager.default.removeItem(at: staging) }
        let handle = try FileHandle(forWritingTo: staging)
        var failure: Error?
        assemble(blocker, state: state) { bytes in
            guard failure == nil else { return }
            do { try handle.write(contentsOf: bytes) } catch { failure = error }
        }
        try handle.close()
        if let failure { throw failure }
        // rename(2) replaces the old file in one step, on the same volume.
        guard rename(staging.path, blocker.activeRulesURL.path) == 0 else { throw CocoaError(.fileWriteUnknown) }
    }

    /// The bytes between a JSON array's brackets, or nil if the array is empty or malformed.
    static func arrayBody(_ data: Data) -> Data.SubSequence? {
        guard let open = data.firstIndex(of: UInt8(ascii: "[")),
              let close = data.lastIndex(of: UInt8(ascii: "]")), open < close
        else { return nil }
        let body = data[data.index(after: open)..<close]
        let isBlank = body.allSatisfy { $0 == 0x20 || $0 == 0x0A || $0 == 0x0D || $0 == 0x09 }
        return isBlank ? nil : body
    }

    /// Everything that affects a blocker's output. Unchanged signature → no reload needed.
    static func signature(for blocker: ContentBlocker, state: ProtectionState) -> String {
        blocker.sections.map { section in
            guard state.isCategoryEnabled(section.category) else { return "-" }
            let modified = (try? section.rulesURL.resourceValues(forKeys: [.contentModificationDateKey]))?
                .contentModificationDate?.timeIntervalSince1970 ?? 0
            let domains = state.exceptionDomains(for: section.category).joined(separator: ",")
            return "\(modified)|\(domains)"
        }.joined(separator: ";")
    }

    private static var signaturesURL: URL { BestBlock.directory("rules").appendingPathComponent("applied-v3.json") }

    /// Deletes files earlier versions left in the shared container (old rule layouts, the
    /// removed Advanced extension's engine), keeping only what the current layout uses.
    public static func removeObsoleteFiles() {
        let fm = FileManager.default
        let rules = BestBlock.directory("rules")
        let keep = Set(RuleSection.allCases.map(\.rulesURL.lastPathComponent)
            + ContentBlocker.allCases.map(\.activeRulesURL.lastPathComponent)
            + [signaturesURL.lastPathComponent, "stats.json"])
        for url in (try? fm.contentsOfDirectory(at: rules, includingPropertiesForKeys: nil)) ?? []
        where !keep.contains(url.lastPathComponent) {
            try? fm.removeItem(at: url)
        }
        try? fm.removeItem(at: BestBlock.containerURL.appendingPathComponent(".webext", isDirectory: true))
        // Left by a write that crashed. Recent ones may belong to a write running right now.
        let staging = BestBlock.directory("staging")
        for url in (try? fm.contentsOfDirectory(at: staging, includingPropertiesForKeys: nil)) ?? []
        where BestBlock.modificationDate(of: url).map({ $0.timeIntervalSinceNow < -3600 }) ?? true {
            try? fm.removeItem(at: url)
        }
    }

    private static let gate = SerialGate()
    private static var lockURL: URL { BestBlock.containerURL.appendingPathComponent("apply.lock") }

    /// Writes the output of every blocker whose inputs changed and reloads it in Safari.
    /// Returns the blockers that were reloaded.
    ///
    /// Runs one at a time, in this process and across the app and its extensions, and reads the
    /// settings once it has its turn. Two runs that overlapped could finish out of order and
    /// record a signature for rules Safari never got, so later runs would skip the reload.
    @discardableResult
    public static func apply(force: Bool = false, progress: RulesProgressHandler? = nil) async -> [ContentBlocker] {
        await apply(force: force, progress: progress) { await $0.reloadInSafari() }
    }

    /// `reload` asks Safari to load a blocker and says whether it did. Tests pass their own.
    static func apply(force: Bool = false, progress: RulesProgressHandler? = nil,
                      reload: @escaping @Sendable (ContentBlocker) async -> Bool) async -> [ContentBlocker] {
        await gate.run {
            await FileLock.withLock(lockURL) { await applyLatest(force: force, progress: progress, reload: reload) }
        }
    }

    private static func applyLatest(force: Bool, progress: RulesProgressHandler?,
                                    reload: @escaping @Sendable (ContentBlocker) async -> Bool) async -> [ContentBlocker] {
        let state = StateStore.load()
        var applied = (try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: signaturesURL))) ?? [:]
        var changed: [(ContentBlocker, String)] = []

        for blocker in ContentBlocker.allCases {
            let signature = signature(for: blocker, state: state)
            guard force || applied[blocker.rawValue] != signature
                    || !FileManager.default.fileExists(atPath: blocker.activeRulesURL.path)
            else { continue }
            do { try writeActiveJSON(for: blocker, state: state) } catch { continue }
            changed.append((blocker, signature))
        }

        // All at once: each reload costs Safari a few seconds even for a one-rule list, so one
        // after another made a change take several times longer to show up.
        // Record a blocker as applied only after Safari took it, so an interrupted run (crash,
        // quit, suspended) or a refused reload is retried next time instead of leaving Safari
        // with stale rules.
        guard !changed.isEmpty else { return [] }
        await progress?(.loading(done: 0, of: changed.count))
        return await withTaskGroup(of: (ContentBlocker, String, Bool).self) { group in
            for (blocker, signature) in changed {
                group.addTask { (blocker, signature, await reload(blocker)) }
            }
            var reloaded: [ContentBlocker] = []
            // Counts only the blockers Safari took: one it refused keeps its old rules, so the
            // count never reaches the total and the app doesn't say the rules are in.
            for await (blocker, signature, ok) in group where ok {
                reloaded.append(blocker)
                await progress?(.loading(done: reloaded.count, of: changed.count))
                applied[blocker.rawValue] = signature
                if let data = try? JSONEncoder().encode(applied) { try? data.write(to: signaturesURL, options: .atomic) }
            }
            if !reloaded.isEmpty {
                let bytes = reloaded.map { blocker in
                    (try? blocker.activeRulesURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
                }.max() ?? 0
                let seconds = RulesProgress.compileSeconds(bytes: bytes)
                if seconds >= RulesProgress.minimumCountdown {
                    await progress?(.compiling(seconds: seconds))
                }
            }
            return reloaded
        }
    }
}

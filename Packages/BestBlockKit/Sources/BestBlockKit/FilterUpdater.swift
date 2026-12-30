import BestBlockCore
import Foundation

/// Downloads fresh lists and recompiles what changed. Every entry point runs through one gate,
/// so a manual update, the scheduled one and launch never convert the same sections at once.
public enum FilterUpdater {
    private static let gate = SerialGate()

    /// Compiles what is missing or stale, else applies current settings. Run at launch.
    public static func prepare(store: FilterListStore = .main, progress: RulesProgressHandler? = nil) async {
        await gate.run { await RuleCompiler(store: store).compileIfNeeded(progress: progress) }
    }

    /// Returns whether any list changed.
    @discardableResult
    public static func updateNow(store: FilterListStore = .main,
                                 conversions: Int = RuleCompiler.foreground,
                                 progress: RulesProgressHandler? = nil) async -> Bool {
        await gate.run { await run(store: store, conversions: conversions, progress: progress) }
    }

    /// Daily refresh when auto-update is on.
    public static func updateIfStale(store: FilterListStore = .main, maxAge: TimeInterval = 24 * 3600,
                                     conversions: Int = RuleCompiler.foreground,
                                     progress: RulesProgressHandler? = nil) async {
        await gate.run {
            let state = StateStore.load()
            guard state.autoUpdateFilters else { return }
            if let last = state.lastFilterUpdate, Date().timeIntervalSince(last) < maxAge { return }
            _ = await run(store: store, conversions: conversions, progress: progress)
        }
    }

    private static func run(store: FilterListStore, conversions: Int, progress: RulesProgressHandler?) async -> Bool {
        let result = await store.update(progress: progress)
        // Compiles from what's on disk, not from `result`: this also finishes a compile that
        // was interrupted after an earlier download.
        let compiler = RuleCompiler(store: store, maxConcurrentConversions: conversions)
        let stale = compiler.staleSections()
        if !stale.isEmpty { await compiler.compile(stale, progress: progress) }
        // Offline, nothing was checked: try again next time rather than in a day.
        if result.reachedServer { StateStore.update { $0.lastFilterUpdate = Date() } }
        return !result.changed.isEmpty
    }
}

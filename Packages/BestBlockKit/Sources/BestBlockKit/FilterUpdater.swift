import BestBlockCore
import Foundation

/// Downloads fresh lists and recompiles what changed.
public enum FilterUpdater {
    public static func updateNow(store: FilterListStore = .main) async -> Bool {
        let changed = await store.update()
        if !changed.isEmpty { await RuleCompiler(store: store).compile(changed) }
        StateStore.update { $0.lastFilterUpdate = Date() }
        return !changed.isEmpty
    }

    /// Daily refresh when auto-update is on.
    public static func updateIfStale(store: FilterListStore = .main, maxAge: TimeInterval = 24 * 3600) async {
        let state = StateStore.load()
        guard state.autoUpdateFilters else { return }
        if let last = state.lastFilterUpdate, Date().timeIntervalSince(last) < maxAge { return }
        _ = await updateNow(store: store)
    }
}

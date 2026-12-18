import BestBlockCore
import BestBlockKit
import Foundation
import Observation
#if os(macOS)
import AppKit
#endif

/// Single source of truth for the UI. Every change is saved to the App Group and
/// pushed to Safari right away.
@Observable @MainActor
final class AppModel {
    private(set) var state = StateStore.load()
    private(set) var stats = CompileStats.load()
    private(set) var blockersEnabledInSafari: [ContentBlocker: Bool] = [:]
    /// nil = can't be detected (iOS before 26.2).
    private(set) var webExtensionEnabled: Bool? = nil
    private(set) var isCompiling = false
    private(set) var isUpdating = false
    /// Where getting rules into Safari has got, nil when there's nothing in progress. Safari only
    /// blocks with the new rules once every blocker has loaded, which takes several seconds.
    private(set) var rulesProgress: RulesProgress?
    /// Set for a few seconds after Safari took new rules: pages already open keep the old ones.
    private(set) var rulesJustLoaded = false

    // Navigation, kept here so any screen can drive it.
    var screen: Screen = .protection
    var sheet: AppSheet?
    /// The sites the Remove sheet asks about.
    var sitesToRemove: [String] = []
    var sitePath: [String] = []
    /// Sites opened from Protection's allowed-sites row: they open on top of Protection, so
    /// back returns there rather than to the Sites list.
    var homePath: [String] = []

    /// Opens a site's details on the screen in front (Protection or Sites).
    func showSite(_ domain: String) {
        if screen == .protection { homePath = [domain] } else { sitePath = [domain] }
    }

    /// Closes a site's details, wherever they were opened.
    func closeSite() {
        if screen == .protection { homePath.removeAll() } else { sitePath.removeAll() }
    }

    @ObservationIgnored private var observer: DarwinNotification.Observer?
    @ObservationIgnored private var loadsRunning = 0
    @ObservationIgnored private var loadedNote: Task<Void, Never>?
    @ObservationIgnored private var applyTask: Task<Void, Never>?
    /// When the files behind `state` and `stats` were last read. Every settings change is
    /// announced to all processes, this one included, so most notifications need no reading.
    @ObservationIgnored private var stateRead = StateStore.modificationDate
    @ObservationIgnored private var statsRead = CompileStats.modificationDate

    init() {
        observer = DarwinNotification.Observer(BestBlock.stateChangedNotification) { [weak self] in
            Task { @MainActor in self?.reloadFromDisk() }
        }
    }

    // MARK: Lifecycle

    /// First launch compiles the bundled lists; later launches just re-apply.
    func start() async {
        // First launch: nothing is blocked until the bundled lists are converted.
        isCompiling = !RuleSection.allCases.allSatisfy { FileManager.default.fileExists(atPath: $0.rulesURL.path) }
        await loadingRules { await FilterUpdater.prepare(progress: $0) }
        isCompiling = false
        reloadFromDisk()
        await refreshSafariStatus()
        await loadingRules { await FilterUpdater.updateIfStale(progress: $0) }
        reloadFromDisk()
    }

    /// Runs `work` and shows its progress. Settings changes, launch and updates can overlap: the
    /// status clears when the last one ends, and says the rules are in only if one loaded any.
    func loadingRules(_ work: (@escaping RulesProgressHandler) async -> Void) async {
        #if DEBUG && os(macOS)
        // Snapshots show demo states; real reloads would replace them mid-capture.
        if Snapshot.isActive { await work { _ in }; return }
        #endif
        loadsRunning += 1
        await work { [weak self] step in await self?.show(step) }
        loadsRunning -= 1
        guard loadsRunning == 0, let last = rulesProgress else { return }
        rulesProgress = nil
        guard case .loading = last else { return }
        rulesJustLoaded = true
        loadedNote?.cancel()
        loadedNote = Task {
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }
            rulesJustLoaded = false
        }
    }

    private func show(_ step: RulesProgress) {
        loadedNote?.cancel()
        rulesJustLoaded = false
        rulesProgress = step
    }

    func reloadFromDisk() {
        let stateDate = StateStore.modificationDate
        if stateDate != stateRead {
            stateRead = stateDate
            let fresh = StateStore.load()
            if fresh != state { state = fresh }
        }
        let statsDate = CompileStats.modificationDate
        if statsDate != statsRead {
            statsRead = statsDate
            let fresh = CompileStats.load()
            if fresh != stats { stats = fresh }
        }
    }

    #if DEBUG
    /// Snapshot tool only: pretend rules are on their way into Safari, or just got there.
    func setDemoRulesProgress(_ step: RulesProgress?, justLoaded: Bool = false) {
        rulesProgress = step
        rulesJustLoaded = justLoaded
    }

    /// Snapshot tool only: pretend Safari reported these states.
    func setDemoSafariStatus(blockers: [ContentBlocker: Bool], webExtension: Bool?) {
        blockersEnabledInSafari = blockers
        webExtensionEnabled = webExtension
        stats = CompileStats.load()
    }
    #endif

    // MARK: Settings

    var isEnabled: Bool {
        get { state.isEnabled }
        set { mutate { $0.isEnabled = newValue } }
    }

    func isOn(_ category: FilterCategory) -> Bool { !state.disabledCategories.contains(category) }

    func set(_ category: FilterCategory, on: Bool) { mutate { $0.setCategory(category, enabled: on) } }

    func setSiteRule(domain: String, disabled: Set<FilterCategory>) {
        mutate { $0.setSiteRule(domain: domain, disabledCategories: disabled) }
    }

    func removeSites(_ domains: [String]) {
        mutate { state in domains.forEach { state.setSiteRule(domain: $0, disabledCategories: []) } }
    }

    var autoUpdate: Bool {
        get { state.autoUpdateFilters }
        set { mutate { $0.autoUpdateFilters = newValue } }
    }

    /// Applies `change` to the latest saved state (the toolbar popup may have changed it since
    /// this model last loaded), then pushes the result to Safari.
    private func mutate(_ change: (inout ProtectionState) -> Void) {
        (state, stateRead) = StateStore.updateDated(change)
        applyTask?.cancel()
        applyTask = Task {
            // People press a key and switch straight to Safari: reloading three blockers takes
            // several seconds, which iOS would otherwise cut short by suspending the app.
            await BackgroundTime.run("Apply settings") {
                // Coalesce rapid toggles into one Safari reload. `apply` reads the settings itself
                // when its turn comes, so a run that started earlier can't win with older ones.
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                await self.loadingRules { await RuleAssembler.apply(progress: $0) }
            }
        }
    }

    // MARK: Filters

    func updateFilters() async {
        guard !isUpdating else { return }
        isUpdating = true
        await loadingRules { _ = await FilterUpdater.updateNow(progress: $0) }
        reloadFromDisk()
        isUpdating = false
    }

    // MARK: Safari setup status

    var setupItems: [SetupItem] {
        ContentBlocker.allCases.map {
            SetupItem(id: $0.identifier, name: $0.displayName, detail: $0.setupDetail, isEnabled: blockersEnabledInSafari[$0])
        } + [
            SetupItem(id: BestBlock.webExtensionID, name: "Best Block",
                      detail: "YouTube ads and the toolbar button. Allow it on youtube.com only.",
                      isEnabled: webExtensionEnabled),
        ]
    }

    /// Required content blockers that are still switched off in Safari.
    var blockersMissing: Int {
        ContentBlocker.allCases.filter { blockersEnabledInSafari[$0] == false }.count
    }

    func refreshSafariStatus() async {
        #if DEBUG && os(macOS)
        // Snapshots show demo states; the real Safari state would replace them.
        if Snapshot.isActive { return }
        #endif
        #if DEBUG
        if StoreDemo.isActive { return }
        #endif
        let blockers = await SafariSettings.blockerStates()
        let webExtension = await SafariSettings.isWebExtensionEnabled()
        // Checked every second or so while Safari's settings are open: only redraw on a change.
        if blockers != blockersEnabledInSafari { blockersEnabledInSafari = blockers }
        if webExtension != webExtensionEnabled { webExtensionEnabled = webExtension }
    }

    var canOpenSafariSettings: Bool { SafariSettings.canOpen }

    func openSafariSettings(for ids: [String]) {
        SafariSettings.open(ids)
        #if os(macOS)
        watchSafariSettings()
        #endif
    }

    #if os(macOS)
    @ObservationIgnored private var safariWatch: Task<Void, Never>?

    /// Safari's settings are another app's window and nothing reports a ticked box, so after
    /// opening them the app checks every second and a half while it's in the background (at most
    /// five minutes), and the status follows along with both windows on screen. Coming back to
    /// the app refreshes it too (`RootView`).
    private func watchSafariSettings() {
        safariWatch?.cancel()
        safariWatch = Task {
            try? await Task.sleep(for: .seconds(1))
            let end = ContinuousClock.now + .seconds(300)
            while !Task.isCancelled, !NSApp.isActive, ContinuousClock.now < end {
                await refreshSafariStatus()
                try? await Task.sleep(for: .seconds(1.5))
            }
        }
    }
    #endif

    /// The extensions to show in Safari's settings: the ones not on yet, or with all on, the web
    /// extension (it has the only per-site permission worth revisiting).
    var safariSettingsTargets: [String] {
        let off = setupItems.filter { $0.isEnabled != true }.map(\.id)
        return off.isEmpty ? [BestBlock.webExtensionID] : off
    }

    /// Straight to Safari's extension settings where the system allows it; otherwise (iOS before
    /// 26.2) the setup steps, which say where to find them.
    func manageSafariExtensions() {
        if canOpenSafariSettings {
            openSafariSettings(for: safariSettingsTargets)
        } else {
            sheet = .setup
        }
    }
}

struct SetupItem: Identifiable, Hashable {
    let id: String
    let name: String
    let detail: String
    /// nil = unknown (iOS before 26.2 can't report web extension state).
    let isEnabled: Bool?
}

extension ContentBlocker {
    var setupDetail: String {
        switch self {
        case .ads: "Ads, pop-ups and annoyances"
        case .privacy: "Trackers and analytics"
        case .security: "Malware, phishing and more trackers"
        }
    }
}

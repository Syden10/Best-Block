import BestBlockCore
import BestBlockKit
import Foundation
import Observation
import SafariServices

/// Single source of truth for the UI. Every change is saved to the App Group and
/// pushed to Safari right away.
@Observable @MainActor
final class AppModel {
    private(set) var state = StateStore.load()
    private(set) var stats = CompileStats.load()
    private(set) var blockersEnabledInSafari: [ContentBlocker: Bool] = [:]
    /// nil = can't be detected on this platform (iOS).
    private(set) var webExtensionEnabled: Bool? = nil
    private(set) var isCompiling = false
    private(set) var isUpdating = false

    // Navigation, kept here so any screen can drive it.
    var screen: Screen = .protection
    var sheet: AppSheet?
    var sitePath: [String] = []

    @ObservationIgnored private var observer: DarwinNotification.Observer?
    @ObservationIgnored private var applyTask: Task<Void, Never>?

    init() {
        observer = DarwinNotification.Observer(BestBlock.stateChangedNotification) { [weak self] in
            Task { @MainActor in self?.reloadFromDisk() }
        }
    }

    // MARK: Lifecycle

    /// First launch compiles the bundled lists; later launches just re-apply.
    func start() async {
        isCompiling = !RuleSection.allCases.allSatisfy { FileManager.default.fileExists(atPath: $0.rulesURL.path) }
        await RuleCompiler(store: .main).compileIfNeeded()
        stats = CompileStats.load()
        isCompiling = false
        await refreshSafariStatus()
        await FilterUpdater.updateIfStale()
        reloadFromDisk()
    }

    func reloadFromDisk() {
        let fresh = StateStore.load()
        if fresh != state { state = fresh }
        stats = CompileStats.load()
    }

    #if DEBUG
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
        let snapshot = StateStore.update(change)
        state = snapshot
        applyTask?.cancel()
        applyTask = Task {
            // Coalesce rapid toggles into one Safari reload.
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            await RuleAssembler.apply(state: snapshot)
        }
    }

    // MARK: Filters

    func updateFilters() async {
        guard !isUpdating else { return }
        isUpdating = true
        _ = await FilterUpdater.updateNow()
        reloadFromDisk()
        isUpdating = false
    }

    // MARK: Safari setup status

    var setupItems: [SetupItem] {
        ContentBlocker.allCases.map {
            SetupItem(id: $0.identifier, name: $0.displayName, detail: $0.setupDetail, isEnabled: blockersEnabledInSafari[$0])
        } + [
            SetupItem(id: BestBlock.webExtensionID, name: "BestBlock",
                      detail: "YouTube ads and the toolbar button. Allow it on youtube.com only.",
                      isEnabled: webExtensionEnabled),
        ]
    }

    /// Required content blockers that are still switched off in Safari.
    var blockersMissing: Int {
        ContentBlocker.allCases.filter { blockersEnabledInSafari[$0] == false }.count
    }

    func refreshSafariStatus() async {
        // Each check is an XPC round trip to Safari: ask about every blocker at once.
        blockersEnabledInSafari = await withTaskGroup(of: (ContentBlocker, Bool).self) { group in
            for blocker in ContentBlocker.allCases {
                group.addTask { (blocker, await blocker.isEnabledInSafari()) }
            }
            var result: [ContentBlocker: Bool] = [:]
            for await (blocker, isEnabled) in group { result[blocker] = isEnabled }
            return result
        }
        #if os(macOS)
        webExtensionEnabled = await Self.isWebExtensionEnabled(BestBlock.webExtensionID)
        #endif
    }

    #if os(macOS)
    func openSafariSettings(for id: String) {
        Self.showSafariPreferences(for: id)
    }

    // The SDK marks this callback main-actor-only (NS_SWIFT_UI_ACTOR), but Safari
    // calls it on an XPC thread, so any Swift closure passed to it traps at runtime.
    // The compiler-generated async variant only resumes a continuation, so it is safe.
    private static func isWebExtensionEnabled(_ id: String) async -> Bool {
        (try? await SFSafariExtensionManager.stateOfSafariExtension(withIdentifier: id))?.isEnabled ?? false
    }

    private nonisolated static func showSafariPreferences(for id: String) {
        SFSafariApplication.showPreferencesForExtension(withIdentifier: id) { _ in }
    }
    #endif
}

struct SetupItem: Identifiable, Hashable {
    let id: String
    let name: String
    let detail: String
    /// nil = unknown (iOS can't report web extension state).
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

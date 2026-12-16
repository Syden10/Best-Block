#if DEBUG
import BestBlockCore
import BestBlockKit
import Foundation

/// Debug-only: tidy demo data for App Store screenshots, in a temporary container so real
/// settings are never touched. On the Mac it is used by `BESTBLOCK_SNAPSHOT=store`; on iPhone
/// and iPad, launch with `BESTBLOCK_STORE_DEMO=dark` (or `light`) and take screenshots by hand:
///
///     SIMCTL_CHILD_BESTBLOCK_STORE_DEMO=dark xcrun simctl launch booted com.nicovazquez.BestBlock \
///         -AppleLanguages "(en)" -AppleLocale en_US
///
/// Safari is shown as fully set up, and the app neither compiles nor downloads anything.
@MainActor
enum StoreDemo {
    /// The appearance asked for on iPhone and iPad, or nil when the demo is off.
    static let appearance: AppAppearance? = ProcessInfo.processInfo.environment["BESTBLOCK_STORE_DEMO"]
        .flatMap(AppAppearance.init(rawValue:))
    static var isActive: Bool { appearance != nil }

    /// Call before anything reads the shared container.
    static func prepare() {
        guard let appearance else { return }
        useTemporaryContainer()
        seed()
        UserDefaults.appSettings.set(appearance.rawValue, forKey: AppAppearance.storageKey)
    }

    static func useTemporaryContainer() {
        BestBlock.containerOverride = FileManager.default.temporaryDirectory
            .appendingPathComponent("bestblock-demo-\(UUID().uuidString)", isDirectory: true)
    }

    /// Sites someone might really allow, and the rule counts of the current bundled lists.
    static func seed() {
        var state = ProtectionState()
        state.setCategory(.annoyances, enabled: true)
        state.setSiteRule(domain: "localnewsdaily.com", disabledCategories: [.ads, .annoyances])
        state.setSiteRule(domain: "indieblog.net", disabledCategories: [.ads])
        state.setSiteRule(domain: "status.mywork.app", disabledCategories: [.privacy])
        state.setSiteRule(domain: "localhost", disabledCategories: Set(FilterCategory.siteCategories))
        state.lastFilterUpdate = Date().addingTimeInterval(-2 * 3600)
        StateStore.update { $0 = state }
        var stats = CompileStats()
        stats.sectionRules = ["ads": 85_957, "annoyances": 25_205, "trackers": 124_583,
                              "trackersExtra": 34_808, "malware": 81_978]
        stats.save()
    }

    static let allOn = Dictionary(uniqueKeysWithValues: ContentBlocker.allCases.map { ($0, true) })
}
#endif

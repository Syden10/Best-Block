#if DEBUG && os(macOS)
import AppKit
import BestBlockCore
import BestBlockKit
import SwiftUI

/// Debug-only: renders every screen as PNG and quits, so the UI can be reviewed without
/// screen-recording permission. Uses a temporary container with demo data; real settings are
/// never touched. The app is sandboxed, so images go to stdout as `SNAPSHOT <name> <base64>`:
///
///     BESTBLOCK_SNAPSHOT=1 "Best Block.app/Contents/MacOS/Best Block" | python3 Scripts/decode-snapshots.py out/
@MainActor
enum Snapshot {
    private static let mode = ProcessInfo.processInfo.environment["BESTBLOCK_SNAPSHOT"]
    static let isActive = mode != nil
    /// `BESTBLOCK_SNAPSHOT=store`: only the App Store screens, with `StoreDemo`'s data.
    private static let isStore = mode == "store"

    /// Call before anything reads the shared container.
    static func prepare() {
        guard isActive else { return }
        if isStore {
            StoreDemo.useTemporaryContainer()
            StoreDemo.seed()
            return
        }
        BestBlock.containerOverride = FileManager.default.temporaryDirectory
            .appendingPathComponent("bestblock-snapshot-\(UUID().uuidString)", isDirectory: true)
        var state = ProtectionState()
        state.setCategory(.annoyances, enabled: true)
        state.setSiteRule(domain: "lanacion.com.ar", disabledCategories: [.ads])
        state.setSiteRule(domain: "localhost", disabledCategories: Set(FilterCategory.siteCategories))
        state.setSiteRule(domain: "github.com", disabledCategories: [.privacy, .youtube])
        // Long domains: the allowed-sites row on Protection must not change its layout for them.
        state.setSiteRule(domain: "averyveryverylongnewspapername.com", disabledCategories: [.ads])
        state.setSiteRule(domain: "another-long-example-site.co.uk", disabledCategories: [.ads])
        state.lastFilterUpdate = Date().addingTimeInterval(-3 * 3600)
        StateStore.update { $0 = state }
        var stats = CompileStats()
        stats.sectionRules = ["ads": 87_410, "annoyances": 22_242, "trackers": 119_595, "trackersExtra": 34_674, "malware": 82_012]
        stats.save()
    }

    static func run(model: AppModel) async {
        guard isActive else { return }
        if isStore { await runStore(model: model); return }
        let allOn = Dictionary(uniqueKeysWithValues: ContentBlocker.allCases.map { ($0, true) })

        for appearance in [NSAppearance.Name.darkAqua, .aqua] {
            NSApp.appearance = NSAppearance(named: appearance)
            let suffix = appearance == .darkAqua ? "dark" : "light"
            UserDefaults.appSettings.set(appearance == .darkAqua ? AppAppearance.dark.rawValue : AppAppearance.light.rawValue,
                                         forKey: AppAppearance.storageKey)
            model.reloadFromDisk()
            model.setDemoSafariStatus(blockers: allOn, webExtension: true)

            for screen in Screen.allCases {
                model.screen = screen
                await capture("\(screen.rawValue)-\(suffix)")
            }
            // The narrowest window a user can make: Protection must keep its side-by-side layout.
            model.screen = .protection
            if let window = NSApp.windows.first(where: { $0.isVisible && $0.sheetParent == nil }) {
                let frame = window.frame
                window.setContentSize(window.contentMinSize)
                await capture("protection-narrowest-\(suffix)")
                window.setFrame(frame, display: true)
            }
            // Settings is taller than the window: the About section only shows scrolled down.
            model.screen = .settings
            try? await Task.sleep(for: .milliseconds(600))
            scrollToEnd(NSApp.windows.first(where: { $0.isVisible && $0.sheetParent == nil }))
            await capture("settings-scrolled-\(suffix)")

            model.screen = .sites
            model.sitePath = ["github.com"]
            await capture("site-detail-\(suffix)")
            model.sitePath = []

            // A site opened from Protection's allowed-sites row: back should say Protection.
            model.screen = .protection
            model.homePath = ["github.com"]
            await capture("protection-site-detail-\(suffix)")
            model.homePath = []

            model.screen = .protection
            model.setDemoSafariStatus(blockers: [.ads: true, .privacy: false, .security: true], webExtension: false)
            await capture("protection-setup-\(suffix)")
            // Settings' Safari row with some extensions off, then none.
            model.screen = .settings
            await capture("settings-some-off-\(suffix)")
            model.setDemoSafariStatus(blockers: [.ads: false, .privacy: false, .security: false], webExtension: false)
            await capture("settings-none-on-\(suffix)")
            model.setDemoSafariStatus(blockers: allOn, webExtension: false)
            await capture("settings-youtube-off-\(suffix)")
            model.setDemoSafariStatus(blockers: [.ads: true, .privacy: false, .security: true], webExtension: false)
            model.screen = .protection
            model.isEnabled = false
            await capture("protection-paused-\(suffix)")
            model.isEnabled = true
            // Some categories off: the readout shows the total and YouTube's light goes out.
            model.set(.privacy, on: false)
            model.set(.youtube, on: false)
            await capture("protection-partial-\(suffix)")
            model.set(.privacy, on: true)
            model.set(.youtube, on: true)

            // First launch, then an update: downloading, converting, on its way into Safari, loaded.
            model.setDemoRulesProgress(.converting(done: 2, of: 7), updating: true, firstLaunch: true)
            await capture("protection-first-launch-\(suffix)")
            model.setDemoRulesProgress(nil, checking: true)
            await capture("protection-checking-\(suffix)")
            model.setDemoRulesProgress(.converting(done: 2, of: 7), updating: true)
            await capture("protection-converting-\(suffix)")
            model.setDemoRulesProgress(.loading(done: 1, of: 3))
            await capture("protection-loading-\(suffix)")
            model.setDemoRulesProgress(.compiling(seconds: 12))
            await capture("protection-compiling-\(suffix)")
            model.setDemoRulesProgress(nil, outcome: .loaded)
            await capture("protection-loaded-\(suffix)")
            model.setDemoRulesProgress(nil, outcome: .refused)
            await capture("protection-refused-\(suffix)")
            model.setDemoRulesProgress(nil)

            // Setup with two extensions still off (Open buttons), then scrolled to the end, then all on.
            model.sheet = .setup
            await capture("setup-\(suffix)")
            scrollSheetToEnd()
            await capture("setup-scrolled-\(suffix)")
            model.setDemoSafariStatus(blockers: allOn, webExtension: true)
            await capture("setup-done-\(suffix)")
            model.sheet = nil
            try? await Task.sleep(for: .milliseconds(600))
            model.sheet = .addSite
            await capture("add-site-\(suffix)")
            model.sheet = nil
            try? await Task.sleep(for: .milliseconds(600))
            model.sitesToRemove = model.state.siteRules.map(\.domain)
            model.sheet = .removeSites
            await capture("remove-sites-\(suffix)")
            model.sheet = nil
            try? await Task.sleep(for: .milliseconds(600))
        }
        NSApp.terminate(nil)
    }

    /// The App Store screens, at a window size that leaves room for a caption on a 2880x1800 image.
    private static func runStore(model: AppModel) async {
        for appearance in [NSAppearance.Name.darkAqua, .aqua] {
            NSApp.appearance = NSAppearance(named: appearance)
            let suffix = appearance == .darkAqua ? "dark" : "light"
            UserDefaults.appSettings.set(appearance == .darkAqua ? AppAppearance.dark.rawValue : AppAppearance.light.rawValue,
                                         forKey: AppAppearance.storageKey)
            model.reloadFromDisk()
            model.setDemoSafariStatus(blockers: StoreDemo.allOn, webExtension: true)
            // The window only exists once the first frame is drawn.
            try? await Task.sleep(for: .milliseconds(600))
            // Key and active, or the traffic lights and switches draw grey.
            NSApp.activate(ignoringOtherApps: true)
            if let window = NSApp.windows.first(where: { $0.isVisible && $0.sheetParent == nil }) {
                window.setContentSize(NSSize(width: 1240, height: 760))
                window.makeKeyAndOrderFront(nil)
            }
            for screen in Screen.allCases {
                model.screen = screen
                await capture("store-\(screen.rawValue)-\(suffix)")
            }
            model.screen = .sites
            model.sitePath = ["localnewsdaily.com"]
            await capture("store-site-detail-\(suffix)")
            model.sitePath = []
            model.screen = .protection
            model.sheet = .setup
            await capture("store-setup-\(suffix)")
            model.sheet = nil
            try? await Task.sleep(for: .milliseconds(600))
        }
        NSApp.terminate(nil)
    }

    /// Renders the main window and, if a sheet is open, the sheet.
    private static func capture(_ name: String) async {
        try? await Task.sleep(for: .milliseconds(1200))
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.sheetParent == nil }) else { return }
        emit(window, name: name)
        if let sheet = window.attachedSheet { emit(sheet, name: "\(name)-sheet") }
    }

    /// Scrolls the open sheet's form to the bottom, to check what stays pinned above it.
    private static func scrollSheetToEnd() {
        scrollToEnd(NSApp.windows.first(where: { $0.isVisible && $0.sheetParent == nil })?.attachedSheet)
    }

    private static func scrollToEnd(_ window: NSWindow?) {
        guard let scrollView = firstScrollView(in: window?.contentView),
              let document = scrollView.documentView else { return }
        let bottom = document.isFlipped ? max(0, document.bounds.height - scrollView.contentView.bounds.height) : 0
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: bottom))
        scrollView.reflectScrolledClipView(scrollView.contentView)
    }

    private static func firstScrollView(in view: NSView?) -> NSScrollView? {
        guard let view else { return nil }
        if let scrollView = view as? NSScrollView { return scrollView }
        return view.subviews.lazy.compactMap { firstScrollView(in: $0) }.first
    }

    private static func emit(_ window: NSWindow, name: String) {
        guard let view = window.contentView?.superview ?? window.contentView,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { return }
        print("SNAPSHOT \(name) \(png.base64EncodedString())")
        fflush(stdout)
    }
}
#endif

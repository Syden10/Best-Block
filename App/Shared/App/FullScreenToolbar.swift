#if os(macOS)
import AppKit
import SwiftUI

/// In full screen, AppKit moves the toolbar into its own window, fills it with a system grey and
/// dims it further with the scroll-edge effect (`NSScrollPocket`), so a band ran across the top:
/// darker than the case in dark, white in light. Neither SwiftUI's toolbar background nor
/// `scrollEdgeEffectHidden` reaches that window, so its background view is painted with `bar`,
/// the top colour of the case, and the pocket is hidden. If a later macOS renames these views,
/// this finds nothing and the system look stays: nothing breaks.
@MainActor
enum FullScreenToolbar {
    private static var observers: [NSObjectProtocol] = []
    private static var appearanceObservation: NSKeyValueObservation?

    static func start() {
        let center = NotificationCenter.default
        // The toolbar window exists once the transition ends; repaint after an appearance change too.
        observers.append(center.addObserver(forName: NSWindow.didEnterFullScreenNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { paint() }
        })
        appearanceObservation = NSApp.observe(\.effectiveAppearance) { _, _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { paint() } }
        }
    }

    static func paint() {
        for window in NSApp.windows where String(describing: type(of: window)).contains("ToolbarFullScreenWindow") {
            guard let root = window.contentView?.superview ?? window.contentView,
                  let background = find("NSTitlebarBackgroundView", in: root).first else { continue }
            for pocket in find("NSScrollPocket", in: background) { pocket.isHidden = true }
            let isDark = window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            background.wantsLayer = true
            background.layer?.backgroundColor = NSColor(KeyTheme.of(isDark ? .dark : .light).bar).cgColor
        }
    }

    private static func find(_ className: String, in view: NSView) -> [NSView] {
        (String(describing: type(of: view)) == className ? [view] : []) + view.subviews.flatMap { find(className, in: $0) }
    }
}
#endif

import BestBlockCore
import BestBlockKit
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppAppearance.storageKey, store: .appSettings) private var appearance = AppAppearance.dark

    var body: some View {
        @Bindable var model = model
        navigation
            .tint(Keycap.accent)
            .appAppearance(appearance)
            .buttonShape()
            .sheet(item: $model.sheet) { sheet in
                Group {
                    switch sheet {
                    case .setup: SetupView()
                    case .addSite: AddSiteSheet()
                    case .removeSites: RemoveSitesSheet()
                    }
                }
                .tint(Keycap.accent)
                .appAppearance(appearance)
                .buttonShape()
            }
            .task {
                #if DEBUG && os(macOS)
                if Snapshot.isActive { await Snapshot.run(model: model); return }
                #endif
                #if DEBUG
                if StoreDemo.isActive {
                    model.reloadFromDisk()
                    model.setDemoSafariStatus(blockers: StoreDemo.allOn, webExtension: true)
                    return
                }
                #endif
                await model.start()
                #if os(iOS)
                await BackgroundRefresh.schedule()
                #else
                // macOS has no app-refresh tasks: check for stale filters every few hours while open.
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(6 * 3600))
                    await model.loadingRules { await FilterUpdater.updateIfStale(progress: $0) }
                    model.reloadFromDisk()
                }
                #endif
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                model.reloadFromDisk()
                Task { await model.refreshSafariStatus() }
            }
            #if os(macOS)
            // A Mac window stays .active when another app is in front, so scenePhase never fires on
            // coming back: from Safari's settings, or after changes in the toolbar popup.
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                model.reloadFromDisk()
                Task { await model.refreshSafariStatus() }
            }
            #endif
    }

    #if os(macOS)
    /// Screens are picked with tabs at the top of the window, over the keyboard case.
    private var navigation: some View {
        @Bindable var model = model
        return model.screen.content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .toolbar {
                if #available(macOS 26, *) {
                    // The tabs draw their own glass, so they can keep an even gap around the selection.
                    ToolbarItem(placement: .principal) { ScreenTabs(selection: $model.screen) }
                        .sharedBackgroundVisibility(.hidden)
                } else {
                    ToolbarItem(placement: .principal) { ScreenTabs(selection: $model.screen) }
                }
            }
            .toolbar(removing: .title)
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
    }
    #else
    private var navigation: some View {
        @Bindable var model = model
        return TabView(selection: $model.screen) {
            ForEach(Screen.allCases) { screen in
                Tab(screen.title, systemImage: screen.symbol, value: screen) { screen.content }
            }
        }
    }
    #endif
}

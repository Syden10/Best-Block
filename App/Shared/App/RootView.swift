import BestBlockCore
import BestBlockKit
import SwiftUI

/// The app's three screens.
enum Screen: String, CaseIterable, Identifiable, Hashable {
    case protection, sites, settings

    var id: Self { self }

    var title: String {
        switch self {
        case .protection: "Protection"
        case .sites: "Sites"
        case .settings: "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .protection: "checkmark.shield"
        case .sites: "globe"
        case .settings: "gearshape"
        }
    }

    @MainActor @ViewBuilder var content: some View {
        switch self {
        // Sites owns its NavigationStack (its path lives in the model).
        case .sites: SitesView()
        case .protection: NavigationStack { HomeView() }
        case .settings: NavigationStack { SettingsView() }
        }
    }
}

/// Sheets, owned by the model so any screen (or the snapshot tool) can present them.
enum AppSheet: String, Identifiable {
    case setup, addSite
    var id: Self { self }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppAppearance.storageKey, store: .appSettings) private var appearance = AppAppearance.dark

    var body: some View {
        @Bindable var model = model
        navigation
            .tint(Keycap.magenta)
            .preferredColorScheme(appearance.colorScheme)
            .sheet(item: $model.sheet) { sheet in
                Group {
                    switch sheet {
                    case .setup: SetupView()
                    case .addSite: AddSiteSheet()
                    }
                }
                .tint(Keycap.magenta)
                .preferredColorScheme(appearance.colorScheme)
            }
            .task {
                #if DEBUG && os(macOS)
                if Snapshot.isActive { await Snapshot.run(model: model); return }
                #endif
                await model.start()
                #if os(iOS)
                await BackgroundRefresh.schedule()
                #else
                // macOS has no app-refresh tasks: check for stale filters every few hours while open.
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(6 * 3600))
                    await FilterUpdater.updateIfStale()
                    model.reloadFromDisk()
                }
                #endif
            }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                model.reloadFromDisk()
                Task { await model.refreshSafariStatus() }
            }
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

#if os(macOS)
/// Tabs at the top of the window: a Liquid Glass capsule with the selected tab sliding inside it.
private struct ScreenTabs: View {
    @Binding var selection: Screen
    @Environment(\.colorScheme) private var scheme
    @Namespace private var tabs

    var body: some View {
        let dark = scheme == .dark
        HStack(spacing: 0) {
            ForEach(Screen.allCases) { screen in
                let selected = screen == selection
                Button { selection = screen } label: {
                    Text(screen.title)
                        .font(.system(size: 13, weight: selected ? .semibold : .regular))
                        .foregroundStyle(dark ? Color.white.opacity(selected ? 1 : 0.62) : Color(hex: 0x15181E).opacity(selected ? 1 : 0.6))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 5)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(dark ? Color.white.opacity(0.18) : .white)
                                    .shadow(color: .black.opacity(dark ? 0 : 0.1), radius: 1.5, y: 1)
                                    .matchedGeometryEffect(id: "selected", in: tabs)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        // Same gap around the selected tab on every side of the glass capsule.
        .padding(4)
        // A faint track over the glass, so the capsule reads the same on any background.
        .background(Capsule().fill(dark ? Color.white.opacity(0.06) : Color(hex: 0xD6DAE0).opacity(0.55)))
        .modifier(TabsGlass())
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selection)
    }
}

/// Liquid Glass on macOS 26; a plain material capsule before it.
private struct TabsGlass: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            content.glassEffect(.regular, in: .capsule)
        } else {
            content.background(.regularMaterial, in: .capsule)
        }
    }
}
#endif

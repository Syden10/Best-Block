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
        case .protection: ProtectionStack()
        case .settings: NavigationStack { SettingsView() }
        }
    }
}

/// Protection, with room to open a site from its allowed-sites row (back returns to Protection).
private struct ProtectionStack: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.homePath) {
            HomeView()
                .navigationDestination(for: String.self) { SiteDetailView(domain: $0) }
        }
    }
}

/// Sheets, owned by the model so any screen (or the snapshot tool) can present them.
enum AppSheet: String, Identifiable {
    case setup, addSite, removeSites
    var id: Self { self }
}

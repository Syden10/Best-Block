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
    case setup, addSite, removeSites
    var id: Self { self }
}

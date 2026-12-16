import BestBlockCore
import SwiftUI

/// Per-site exceptions. A site with every category off is "allowlisted".
struct SitesView: View {
    @Environment(AppModel.self) private var model
    @State private var search = ""

    private var rules: [SiteRule] {
        let all = model.state.siteRules
        return search.isEmpty ? all : all.filter { $0.domain.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        @Bindable var model = model
        NavigationStack(path: $model.sitePath) {
            Group {
                if model.state.siteRules.isEmpty {
                    ContentUnavailableView {
                        Label("No Site Exceptions", systemImage: "globe")
                    } description: {
                        Text("Best Block blocks everywhere. Add a site to allow it, or to switch off only some blocking there. You can also use the Best Block button in Safari's toolbar.")
                    } actions: {
                        Button("Add Site…") { model.sheet = .addSite }
                    }
                    .frame(maxWidth: 560)
                } else {
                    Form {
                        Section {
                            ForEach(rules) { rule in
                                SiteListRow(rule: rule) { model.removeSites([rule.domain]) }
                            }
                            .onDelete { offsets in model.removeSites(offsets.map { rules[$0].domain }) }
                        } header: {
                            // At the top, so a long list never has to be scrolled to clear it.
                            HStack(alignment: .firstTextBaseline) {
                                Text(countTitle)
                                Spacer()
                                if !rules.isEmpty {
                                    Button(removeAllTitle) {
                                        model.sitesToRemove = rules.map(\.domain)
                                        model.sheet = .removeSites
                                    }
                                        #if os(macOS)
                                        .controlSize(.small)
                                        #endif
                                }
                            }
                        } footer: {
                            Text("Exceptions also apply to subdomains.")
                        }
                    }
                    .formStyle(.grouped)
                    .readableWidth()
                    .searchable(text: $search, prompt: "Search")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .keycapBackground()
            .navigationTitle("Sites")
            .navigationDestination(for: String.self) { SiteDetailView(domain: $0) }
            .toolbar {
                #if os(iOS)
                if !model.state.siteRules.isEmpty {
                    ToolbarItem(placement: .topBarLeading) { EditButton() }
                }
                #endif
                ToolbarItem(placement: .primaryAction) {
                    Button("Add Site", systemImage: "plus") { model.sheet = .addSite }
                        .help("Add a site exception")
                }
            }
            // A search that matched only removed sites would leave an empty list behind.
            .onChange(of: model.state.siteRules) { if rules.isEmpty { search = "" } }
        }
    }

    private var countTitle: String {
        let total = model.state.siteRules.count
        let sites = total == 1 ? "1 site" : "\(total) sites"
        return search.isEmpty ? sites : "\(rules.count) of \(sites)"
    }

    /// With a search, the button removes only the sites it found: a quick way to clear a group.
    private var removeAllTitle: String {
        search.isEmpty ? "Remove All…" : "Remove \(rules.count) Found…"
    }
}

/// A site in the list. On the Mac, pointing at it shows a remove button, so clearing several
/// sites takes one click each, without opening them. iPhone has swipe and Edit for the same.
private struct SiteListRow: View {
    let rule: SiteRule
    let remove: () -> Void
    @State private var isHovered = false

    var body: some View {
        NavigationLink(value: rule.domain) { SiteRow(rule: rule) }
            #if os(macOS)
            .overlay(alignment: .trailing) {
                if isHovered {
                    Button("Remove Exception", systemImage: "minus.circle.fill", action: remove)
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .font(.title3)
                        // White minus on red, like iPhone's delete control in Edit.
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .red)
                        .help("Remove exception")
                        // Clear of the row's chevron.
                        .padding(.trailing, 28)
                }
            }
            .onHover { isHovered = $0 }
            #endif
            .contextMenu {
                Button("Remove Exception", role: .destructive, action: remove)
            }
            .accessibilityAction(named: "Remove Exception", remove)
    }
}

private struct SiteRow: View {
    let rule: SiteRule

    private var summary: String {
        if rule.isAllowlisted { return "Everything allowed" }
        return rule.disabledCategories.sorted().map(\.siteTitle).formatted(.list(type: .and)) + " allowed"
    }

    var body: some View {
        RowLabel(title: rule.domain, subtitle: summary) { SiteBadge(domain: rule.domain) }
    }
}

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
                        Text("BestBlock blocks everywhere. Add a site to allow it, or to switch off only some blocking there. You can also use the BestBlock button in Safari's toolbar.")
                    } actions: {
                        Button("Add Site…") { model.sheet = .addSite }
                    }
                } else {
                    Form {
                        Section {
                            ForEach(rules) { rule in
                                NavigationLink(value: rule.domain) { SiteRow(rule: rule) }
                                    .contextMenu {
                                        Button("Remove Exception", role: .destructive) { model.removeSites([rule.domain]) }
                                    }
                            }
                            .onDelete { offsets in model.removeSites(offsets.map { rules[$0].domain }) }
                        } footer: {
                            Text("Exceptions also apply to subdomains.")
                        }
                    }
                    .formStyle(.grouped)
                    .searchable(text: $search, prompt: "Search")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .keycapBackground()
            .navigationTitle("Sites")
            .navigationDestination(for: String.self) { SiteDetailView(domain: $0) }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add Site", systemImage: "plus") { model.sheet = .addSite }
                        .help("Add a site exception")
                }
            }
        }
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

struct SiteDetailView: View {
    @Environment(AppModel.self) private var model
    let domain: String

    private var disabled: Set<FilterCategory> { model.state.rule(for: domain)?.disabledCategories ?? [] }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    SiteBadge(domain: domain, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(domain).font(.title3.weight(.semibold))
                        Text("Includes all subdomains").font(.callout).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                Toggle("Allow everything on this site", isOn: Binding(
                    get: { disabled.isSuperset(of: FilterCategory.siteCategories) },
                    set: { model.setSiteRule(domain: domain, disabled: $0 ? Set(FilterCategory.siteCategories) : []) }
                ))
                .toggleStyle(.switch)
                .tint(Keycap.magenta)
            }

            Section("Block on this site") {
                ForEach(FilterCategory.siteCategories) { category in
                    CategoryToggle(category: category, title: category.siteTitle, showsSubtitle: false, isOn: Binding(
                        get: { !disabled.contains(category) },
                        set: { on in
                            var next = disabled
                            if on { next.remove(category) } else { next.insert(category) }
                            model.setSiteRule(domain: domain, disabled: next)
                        }
                    ))
                }
            }

            Section {
                Button("Remove Exception", role: .destructive) {
                    model.removeSites([domain])
                    model.sitePath.removeAll()
                }
            }
        }
        .formStyle(.grouped)
        .keycapBackground()
        .navigationTitle(domain)
    }
}

struct AddSiteSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var input = ""
    @State private var allowAll = true
    @FocusState private var isFocused: Bool

    private var domain: String? { Domain.normalize(input) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Website", text: $input, prompt: Text("example.com, localhost or 192.168.1.10"))
                        .autocorrectionDisabled()
                        .focused($isFocused)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        #endif
                        .onSubmit(add)
                } footer: {
                    Group {
                        if !input.isEmpty, domain == nil {
                            Text("Enter a website address, localhost or an IP address.").foregroundStyle(.red)
                        } else if let domain, domain != input.trimmingCharacters(in: .whitespaces).lowercased() {
                            Text("Will be added as \(domain)")
                        } else {
                            Text("Subdomains are included. Ports and paths are ignored.")
                        }
                    }
                }

                Section {
                    Toggle("Allow everything", isOn: $allowAll).toggleStyle(.switch).tint(Keycap.magenta)
                } footer: {
                    Text(allowAll ? "Nothing will be blocked on this site." : "Ads will be allowed. Fine-tune the rest after adding.")
                }
            }
            .formStyle(.grouped)
            .keycapBackground()
            .navigationTitle("Add Site")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Add", action: add).disabled(domain == nil).tint(Keycap.magenta) }
            }
        }
        .onAppear { isFocused = true }
        #if os(macOS)
        .frame(width: 440, height: 300)
        #endif
    }

    private func add() {
        guard let domain else { return }
        model.setSiteRule(domain: domain, disabled: allowAll ? Set(FilterCategory.siteCategories) : [.ads])
        dismiss()
        if !allowAll { model.sitePath = [domain] }
    }
}

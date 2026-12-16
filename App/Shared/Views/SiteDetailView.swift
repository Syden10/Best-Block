import BestBlockCore
import SwiftUI

/// One site's exceptions: everything allowed, or category by category.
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
                    model.closeSite()
                }
            }
        }
        .formStyle(.grouped)
        .readableWidth()
        .keycapBackground()
        .navigationTitle(domain)
    }
}

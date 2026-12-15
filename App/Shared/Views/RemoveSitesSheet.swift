import BestBlockCore
import SwiftUI

/// Asks before removing several exceptions. A sheet of the app's own rather than a system dialog,
/// whose red-on-red button can't be restyled and reads at about 2.3:1 in dark mode.
struct RemoveSitesSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private var domains: [String] { model.sitesToRemove }
    private static let listed = 5

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(domains.prefix(Self.listed), id: \.self) { domain in
                        HStack(spacing: Metrics.rowSpacing) {
                            SiteBadge(domain: domain)
                            Text(domain).lineLimit(1).truncationMode(.middle)
                        }
                    }
                    if domains.count > Self.listed {
                        Text("and \(domains.count - Self.listed) more").foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("Best Block will block on \(domains.count == 1 ? "this site" : "these sites") again.")
                }
            }
            .formStyle(.grouped)
            .sheetTitle(domains.count == 1 ? "Remove Exception" : "Remove \(domains.count) Exceptions")
            .keycapBackground()
            .sheetActions("Remove", onConfirm: {
                model.removeSites(domains)
                dismiss()
            }, onCancel: { dismiss() })
        }
        #if os(macOS)
        .frame(width: 440, height: 440)
        #else
        .presentationDetents([.medium, .large])
        #endif
    }
}

import BestBlockCore
import SwiftUI

/// Checklist for switching the extensions on in Safari.
struct SetupView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private var steps: [LocalizedStringKey] {
        #if os(iOS)
        ["Open the **Settings** app",
         "Go to **Apps → Safari → Extensions**",
         "Turn on every **BestBlock** item below",
         "For **BestBlock**, allow youtube.com and set other websites to **Ask**"]
        #else
        ["Click **Open** next to an extension below",
         "Tick every **BestBlock** item in Safari's Extensions settings",
         "For **BestBlock**, allow youtube.com and set other websites to **Ask**"]
        #endif
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .firstTextBaseline, spacing: Metrics.rowSpacing) {
                            Text("\(index + 1)")
                                .font(.callout.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.white)
                                .frame(width: Metrics.badge, height: Metrics.badge)
                                .background(Keycap.magenta.gradient, in: .circle)
                                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
                            Text(step)
                        }
                    }
                } header: {
                    Text("How to")
                }

                Section {
                    ForEach(model.setupItems) { item in
                        HStack(spacing: Metrics.rowSpacing) {
                            RowLabel(title: item.name, subtitle: item.detail) {
                                IconBadge(symbol: "puzzlepiece.extension.fill", tint: .gray)
                            }
                            Spacer()
                            status(for: item)
                        }
                    }
                } header: {
                    Text("Extensions")
                } footer: {
                    Text("Safari applies BestBlock's rules itself, so the blockers never see the pages you visit. The BestBlock extension only needs youtube.com.")
                }
            }
            .formStyle(.grouped)
            .keycapBackground()
            .navigationTitle("Safari Setup")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.tint(Keycap.magenta) }
                ToolbarItem(placement: .primaryAction) {
                    Button("Refresh", systemImage: "arrow.clockwise") { Task { await model.refreshSafariStatus() } }
                        .help("Check again")
                }
            }
        }
        .task { await model.refreshSafariStatus() }
        #if os(macOS)
        .frame(width: 560, height: 580)
        #endif
    }

    @ViewBuilder private func status(for item: SetupItem) -> some View {
        switch item.isEnabled {
        case true?:
            StatusPill(text: "On", tint: .green)
        case false?:
            #if os(macOS)
            Button("Open") { model.openSafariSettings(for: item.id) }
            #else
            StatusPill(text: "Off", tint: .red)
            #endif
        case nil:
            StatusPill(text: "Check in Settings", tint: .secondary)
        }
    }
}

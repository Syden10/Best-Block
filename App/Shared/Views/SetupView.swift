import BestBlockCore
import SwiftUI

/// Checklist for switching the extensions on in Safari.
struct SetupView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private var steps: [LocalizedStringKey] {
        let youtube: LocalizedStringKey = "For **BestBlock**, allow youtube.com. Leave other websites on **Ask**."
        #if os(macOS)
        return ["Open Safari's **Extensions** settings and tick every **BestBlock** item", youtube]
        #else
        // Before iOS 26.2 the app can't open Safari's settings, so the path is spelled out.
        return [model.canOpenSafariSettings
                    ? "Open Safari's **Extensions** settings and turn on every **BestBlock** item"
                    : "In **Settings**, go to **Apps → Safari → Extensions** and turn on every **BestBlock** item",
                youtube]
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
                            if index == 0, model.canOpenSafariSettings {
                                Spacer()
                                Button("Open") { model.openSafariSettings(for: settingsTargets) }
                            }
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

                SafariButtonLegend()
            }
            .formStyle(.grouped)
            .sheetTitle("Safari Setup")
            .keycapBackground()
            .sheetActions("Done") { dismiss() }
        }
        .task { await model.refreshSafariStatus() }
        #if os(macOS)
        // Coming back from Safari's settings: show what changed there without a refresh button.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await model.refreshSafariStatus() }
        }
        .frame(width: 560, height: 700)
        #endif
    }

    /// The extensions still off (iOS highlights them all, the Mac opens the first), else BestBlock,
    /// whose website access the last step is about.
    private var settingsTargets: [String] {
        let off = model.setupItems.filter { $0.isEnabled != true }.map(\.id)
        return off.isEmpty ? [BestBlock.webExtensionID] : off
    }

    @ViewBuilder private func status(for item: SetupItem) -> some View {
        switch item.isEnabled {
        case true?:
            StatusPill(text: "On", tint: .green)
        case false?, nil:
            // The same on both platforms: a way there when the app can open Safari's settings.
            if model.canOpenSafariSettings {
                Button("Open") { model.openSafariSettings(for: [item.id]) }
            } else if item.isEnabled == false {
                StatusPill(text: "Off", tint: .red)
            } else {
                StatusPill(text: "Check in Settings", tint: .secondary)
            }
        }
    }
}

/// What the BestBlock button in Safari's toolbar looks like and why. Safari dims it on every site the
/// extension can't access, which is all but YouTube, and people read grey as "off".
private struct SafariButtonLegend: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    #if os(macOS)
    private let click = "click"
    #else
    private let click = "tap"
    #endif

    var body: some View {
        Section {
            ButtonStateRow(title: "Grey on most sites",
                           detail: "That's normal. Ads, trackers and threats are still blocked: Safari does that without the button.",
                           isDimmed: true)
            ButtonStateRow(title: "Pink on YouTube",
                           detail: "It removes video ads there, also in YouTube players on other sites.")
            ButtonStateRow(title: "Pink after you \(click) it on another site",
                           detail: "Safari let it read that site's address, so you can turn blocking off or on there. Protection was on before and stays on.",
                           showsPointer: true)
        } header: {
            Text("The BestBlock button in Safari")
        } footer: {
            Text("You never need to \(click) it. To make an exception for a site without giving it access, use [Sites](bestblock://sites).")
                // The link never leaves the app: it closes Setup and shows Sites.
                .environment(\.openURL, OpenURLAction { _ in
                    dismiss()
                    model.sitePath = []
                    model.screen = .sites
                    return .handled
                })
        }
    }
}

private struct ButtonStateRow: View {
    let title: String
    let detail: String
    var isDimmed = false
    var showsPointer = false

    var body: some View {
        HStack(alignment: .top, spacing: Metrics.rowSpacing) {
            Image(isDimmed ? "SafariButtonGrey" : "SafariButton")
                .resizable()
                .frame(width: 24, height: 24)
                // Roughly how Safari draws a button that has no access to the page.
                .opacity(isDimmed ? 0.55 : 1)
                .overlay(alignment: .bottomTrailing) {
                    if showsPointer {
                        #if os(macOS)
                        Image(systemName: "cursorarrow").font(.system(size: 13)).offset(x: 6, y: 6)
                        #else
                        Image(systemName: "hand.point.up.left.fill").font(.system(size: 13)).offset(x: 6, y: 6)
                        #endif
                    }
                }
                .frame(width: Metrics.badge)
                .padding(.top, 2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

import BestBlockCore
import SwiftUI

/// The Settings row that says whether Best Block's Safari extensions are on. The whole row opens
/// Safari's extension settings, so it stays the way in even when nothing needs doing:
/// "Ready" with a chevron when the blockers are on, a lit "Turn On…" when one is off. The YouTube
/// extension is optional, so it being off is only mentioned, like the Protection banner ignores it.
struct SafariExtensionsRow: View {
    let items: [SetupItem]
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: Metrics.rowSpacing) {
                IconBadge(symbol: "safari.fill", tint: .blue)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Safari Extensions")
                        .foregroundStyle(.primary)
                    Text(summary)
                        .font(.callout)
                        .foregroundStyle(needsAttention ? AnyShapeStyle(Keycap.attention) : AnyShapeStyle(.secondary))
                }
                Spacer(minLength: 8)
                if !needsAttention {
                    // The symbol sits inside the text run, so the font lines it up with the word
                    // and a normal space keeps them together at any text size. The chevron is a
                    // separate item, centred on that line by the stack and set further apart.
                    HStack(alignment: .center, spacing: 12) {
                        Text("\(Image(systemName: "checkmark.circle.fill")) Ready")
                            .foregroundStyle(Keycap.accent)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                } else {
                    Text("Turn On…")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Keycap.magenta, in: .capsule)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .animation(KeyMotion.light, value: off)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens Safari's extension settings")
    }

    /// Short names of the extensions Safari reports as off. An extension whose state can't be
    /// read (the web extension before iOS 26.2) counts as neither on nor off.
    private var off: [String] {
        items.filter { $0.isEnabled == false }.map(\.shortName)
    }

    /// Only a content blocker being off matters enough to ask: without them nothing is blocked.
    private var needsAttention: Bool {
        items.contains { $0.isEnabled == false && !$0.isWebExtension }
    }

    private var summary: String {
        let known = items.filter { $0.isEnabled != nil }
        if !off.isEmpty {
            if off.count == items.count { return "None are on yet" }
            if !needsAttention { return "All blockers are on, YouTube is off" }
            return "\(off.formatted(.list(type: .and))) \(off.count == 1 ? "is" : "are") off"
        }
        return known.count == items.count ? "All \(items.count) are on" : "All blockers are on"
    }
}

private extension SetupItem {
    var isWebExtension: Bool { id == BestBlock.webExtensionID }

    /// "Privacy" rather than "Best Block Privacy"; the web extension is the YouTube one.
    var shortName: String {
        isWebExtension ? "YouTube" : name.replacingOccurrences(of: "Best Block ", with: "")
    }
}

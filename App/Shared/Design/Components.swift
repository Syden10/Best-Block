import BestBlockCore
import SwiftUI

// Small building blocks shared by every screen, so rows line up the same way everywhere.

/// A white symbol on a tinted rounded square, like the icons in System Settings.
struct IconBadge: View {
    let symbol: String
    let tint: Color
    var size: CGFloat = Metrics.badge

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tint.gradient, in: .rect(cornerRadius: size * 0.27, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A site's initial on a color derived from its name. Drawn locally: no favicon requests,
/// so the app never contacts the sites you list.
struct SiteBadge: View {
    let domain: String
    var size: CGFloat = Metrics.badge

    private static let palette: [Color] = [.blue, .indigo, .purple, .pink, .orange, .teal, .green, .cyan]

    private var color: Color {
        // Stable across launches (unlike `hashValue`).
        Self.palette[domain.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } % Self.palette.count]
    }

    var body: some View {
        Text(domain.first.map { String($0).uppercased() } ?? "?")
            .font(.system(size: size * 0.5, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color.gradient, in: .rect(cornerRadius: size * 0.27, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// A short status in a tinted capsule ("On", "Off").
struct StatusPill: View {
    let text: String
    let tint: Color
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            // System red and green on their own tint read at about 3.5:1; push the text towards
            // the label colour so small text reaches 4.5:1.
            .foregroundStyle(tint.mix(with: scheme == .dark ? .white : .black, by: 0.4))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.14), in: .capsule)
    }
}

/// Icon, title and optional subtitle: the leading part of every row.
struct RowLabel<Icon: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder let icon: Icon

    var body: some View {
        HStack(spacing: Metrics.rowSpacing) {
            icon
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let subtitle {
                    Text(subtitle).font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// A category with its switch.
struct CategoryToggle: View {
    let category: FilterCategory
    var title: String?
    var showsSubtitle = true
    @Binding var isOn: Bool

    var body: some View {
        let title = title ?? category.title
        // The switch is a separate trailing view so it is centered on two-line rows
        // (a Toggle's own label pins the switch to the first line).
        HStack(spacing: Metrics.rowSpacing) {
            RowLabel(title: title, subtitle: showsSubtitle ? category.subtitle : nil) {
                IconBadge(symbol: category.symbol, tint: category.tint)
            }
            Spacer(minLength: 12)
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(.switch).tint(Keycap.magenta)
        }
        .accessibilityRepresentation { Toggle(title, isOn: $isOn) }
    }
}

enum Metrics {
    #if os(macOS)
    static let badge: CGFloat = 26
    static let rowSpacing: CGFloat = 10
    #else
    static let badge: CGFloat = 30
    static let rowSpacing: CGFloat = 12
    #endif
}

extension FilterCategory {
    var tint: Color {
        switch self {
        case .ads: .red
        case .annoyances: .purple
        case .privacy: .blue
        case .security: .orange
        case .youtube: .pink
        }
    }
}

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
    /// About what the Mac's grouped forms use: wider rows are hard to read across.
    static let readableWidth: CGFloat = 700
}

extension View {
    /// On iPad, keeps a form or list to a readable column, like on the Mac, while the whole
    /// width still scrolls. Phones are narrower than the column, so nothing changes there.
    func readableWidth() -> some View {
        #if os(iOS)
        modifier(ReadableWidth())
        #else
        self
        #endif
    }
}

#if os(iOS)
private struct ReadableWidth: ViewModifier {
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        let margin = (width - Metrics.readableWidth) / 2
        Group {
            // Any content margin, even zero, replaces the inset-grouped form's own side margins.
            if margin > 20 {
                content.contentMargins(.horizontal, margin, for: .scrollContent)
            } else {
                content
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}
#endif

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

/// A sheet's title. On the Mac a sheet's toolbar indents its title as if it had window buttons, so
/// the title is drawn as a bar of its own, in line with the form's section headers. The bar is
/// opaque: the form scrolls under it.
private struct SheetTitle: ViewModifier {
    let title: String
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                Text(title)
                    .font(.title2.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 30)
                    .padding(.top, 20)
                    .padding(.bottom, 12)
                    .background(KeyTheme.of(scheme).bar)
                    .overlay(alignment: .bottom) { Divider() }
            }
        #else
        content.navigationTitle(title)
        #endif
    }
}

extension View {
    func sheetTitle(_ title: String) -> some View { modifier(SheetTitle(title: title)) }
}

/// A sheet's Cancel and confirm buttons. On the Mac a sheet's toolbar puts them on a bar in the
/// system window colour, which ignores the app's light and dark backgrounds; this draws them on the
/// sheet's own background instead, with the same Esc and Return shortcuts. iPhone keeps them in
/// the navigation bar.
private struct SheetActions: ViewModifier {
    let confirm: String
    let isEnabled: Bool
    let onConfirm: () -> Void
    let onCancel: (() -> Void)?
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                HStack(spacing: 12) {
                    Spacer()
                    if let onCancel {
                        Button("Cancel", action: onCancel)
                            .keyboardShortcut(.cancelAction)
                    }
                    Button(confirm, action: onConfirm)
                        .keyboardShortcut(.defaultAction)
                        .buttonStyle(.borderedProminent)
                        .tint(Keycap.magenta)
                        .disabled(!isEnabled)
                }
                .controlSize(.large)
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .background(KeyTheme.of(scheme).barBottom)
                .overlay(alignment: .top) { Divider() }
            }
        #else
        content
            .toolbar {
                if let onCancel {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: onCancel) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(confirm, action: onConfirm).disabled(!isEnabled)
                }
            }
        #endif
    }
}

extension View {
    func sheetActions(_ confirm: String, isEnabled: Bool = true, onConfirm: @escaping () -> Void,
                      onCancel: (() -> Void)? = nil) -> some View {
        modifier(SheetActions(confirm: confirm, isEnabled: isEnabled, onConfirm: onConfirm, onCancel: onCancel))
    }
}

extension View {
    /// Capsule buttons everywhere on the Mac. Large buttons, like a sheet's Done, are capsules by
    /// default and smaller ones rounded rectangles; one shape keeps them looking like one set.
    func buttonShape() -> some View {
        #if os(macOS)
        buttonBorderShape(.capsule)
        #else
        self
        #endif
    }
}

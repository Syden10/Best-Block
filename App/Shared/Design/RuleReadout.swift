import SwiftUI

/// A small recessed display under the main key: how many rules Safari is applying, and an
/// indicator light for YouTube, which works by script and has no rules to count. When some
/// categories are off, the total joins the label ("191.664 of 345.933 rules").
struct RuleReadout: View {
    let active: Int
    let total: Int
    let youTubeOn: Bool

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let theme = KeyTheme.of(scheme)
        HStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(active.formatted())
                    .font(.system(size: 16, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Keycap.accent)
                    .contentTransition(.numericText(value: Double(active)))
                if active < total {
                    Text("of \(total.formatted())")
                        .monospacedDigit()
                        .transition(.opacity)
                }
                Text("rules")
            }
            .font(.system(size: 12))
            .foregroundStyle(theme.readoutLabel)
            Capsule()
                .fill(theme.ledOff)
                .frame(width: 1, height: 14)
            HStack(spacing: 5) {
                IndicatorLight(isOn: youTubeOn)
                Text("YouTube")
                    .font(.system(size: 12))
                    .foregroundStyle(youTubeOn ? theme.legend : theme.readoutLabel)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(theme.tray.shadow(.inner(color: .black.opacity(theme.trayShadow * 0.6), radius: 2, y: 1)),
                    in: .capsule)
        .animation(KeyMotion.light, value: active)
        .animation(KeyMotion.light, value: youTubeOn)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Rules active")
        .accessibilityValue(accessibilityValue)
    }

    private var accessibilityValue: String {
        let rules = active < total ? "\(active.formatted()) of \(total.formatted())" : active.formatted()
        return "\(rules), YouTube blocking \(youTubeOn ? "on" : "off")"
    }
}

/// A key's indicator LED, like caps lock: magenta with a little of the backlight when on,
/// the colour of an unlit key when off.
struct IndicatorLight: View {
    let isOn: Bool
    var size: CGFloat = 7

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let theme = KeyTheme.of(scheme)
        Circle()
            .fill(isOn ? Keycap.magenta : theme.ledOff)
            .frame(width: size, height: size)
            .shadow(color: Keycap.glow.opacity(isOn ? 0.7 * theme.glowStrength : 0), radius: 3)
            .accessibilityHidden(true)
    }
}

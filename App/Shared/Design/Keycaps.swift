import BestBlockCore
import SwiftUI

// The app is drawn as a small keyboard: one big round key for all protection, one key per
// category. A key that is on sits pressed down and lit. The big key's backlight follows how
// much protection is on, so it is only fully bright with everything on.

// MARK: - Motion

extension EnvironmentValues {
    /// True while the pointer or finger is holding a key down.
    @Entry var keyHeld = false
}

/// Holds a key down while it is pressed.
///
/// Releasing a button ends the press first and runs its action a moment later. Clearing "held"
/// straight away would let the key start rising and then drop again when it switches on: a
/// visible bounce. So the key stays down until the action has landed, then settles once.
struct KeyPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HeldLatch(isPressed: configuration.isPressed) { configuration.label }
    }
}

private struct HeldLatch<Label: View>: View {
    let isPressed: Bool
    @ViewBuilder let label: Label
    @State private var held = false
    @State private var pendingRelease: Task<Void, Never>?

    var body: some View {
        label
            .environment(\.keyHeld, held)
            .onChange(of: isPressed) { _, pressed in
                // A new press cancels the last release, or it would lift the key mid-press.
                pendingRelease?.cancel()
                if pressed {
                    held = true
                } else {
                    pendingRelease = Task {
                        try? await Task.sleep(for: .milliseconds(80))
                        guard !Task.isCancelled else { return }
                        held = false
                    }
                }
            }
    }
}

enum KeyMotion {
    /// Going down: fast, like a key bottoming out. No springs anywhere, so nothing overshoots.
    static let press = Animation.easeOut(duration: 0.08)
    /// Coming back up or settling: quick start, soft landing.
    static let release = Animation.timingCurve(0.2, 0, 0, 1, duration: 0.22)
    /// Light and colour: a little slower, so the backlight fades rather than blinks.
    static let light = Animation.easeOut(duration: 0.4)

    /// A click you can feel on a Force Touch trackpad or iPhone.
    static var feedback: SensoryFeedback {
        #if os(iOS)
        .impact(weight: .medium, intensity: 0.8)
        #else
        .levelChange
        #endif
    }
}

/// The side of a key: darker towards the bottom, like a real keycap's skirt.
private func skirt(_ color: Color, dark: Bool) -> LinearGradient {
    LinearGradient(colors: [color.mix(with: .white, by: dark ? 0 : 0.25), color.mix(with: .black, by: dark ? 0.28 : 0.1)],
                   startPoint: .top, endPoint: .bottom)
}

// MARK: - Main key

/// The round key that turns all protection on or off. Its light dims as categories go off.
struct MasterKey: View {
    @Binding var isOn: Bool
    /// 0...1, see `AppModel.backlight`.
    let level: Double
    var size: CGFloat = 176

    var body: some View {
        Button { isOn.toggle() } label: {
            MasterKeyFace(isOn: isOn, level: level, size: size)
        }
        .buttonStyle(KeyPressStyle())
        .sensoryFeedback(KeyMotion.feedback, trigger: isOn)
        .accessibilityLabel("Protection")
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
        .accessibilityHint("Turns all blocking on or off")
    }
}

private struct MasterKeyFace: View {
    let isOn: Bool
    let level: Double
    let size: CGFloat

    @Environment(\.keyHeld) private var held
    @Environment(\.colorScheme) private var scheme
    private var theme: KeyTheme { .of(scheme) }

    /// Height of the skirt below a fully raised key.
    private let skirtHeight: CGFloat = 12
    /// How far the top has moved down: none when off, most of the way when on, all the way while held.
    private var travel: CGFloat { held || isOn ? 7 : 0 }

    private var topColors: [Color] {
        guard isOn else { return theme.masterOff }
        return [theme.masterDim[0].mix(with: Color(hex: 0xFF4FA5), by: level),
                theme.masterDim[1].mix(with: Keycap.magenta, by: level)]
    }

    private var side: Color {
        isOn ? theme.masterDimSide.mix(with: theme.litSide, by: level) : theme.raisedSide
    }

    private var legend: Color {
        isOn ? theme.masterDimLegend.mix(with: .white, by: level) : theme.legend.opacity(theme.isDark ? 1 : 0.82)
    }

    var body: some View {
        let glow = isOn ? (0.12 + 0.5 * level) * theme.glowStrength : 0
        ZStack(alignment: .top) {
            // Backlight: a soft pool of light around the key, brighter with more protection.
            // The gradient fades to nothing well inside its frame, so it has no edge.
            Circle()
                .fill(RadialGradient(stops: [
                    .init(color: Keycap.glow.opacity(glow), location: 0.5),
                    .init(color: Keycap.glow.opacity(glow * 0.45), location: 0.62),
                    .init(color: Keycap.glow.opacity(glow * 0.15), location: 0.78),
                    .init(color: Keycap.glow.opacity(0), location: 1),
                ], center: .center, startRadius: 0, endRadius: size * (0.78 + 0.14 * level)))
                .frame(width: size * 2, height: size * 2)
                .offset(y: travel - size / 2 + 4)
                .allowsHitTesting(false)

            // Skirt, fixed to the case; less of it shows as the top goes down.
            Circle()
                .fill(skirt(side, dark: theme.isDark))
                .frame(width: size, height: size)
                .offset(y: skirtHeight)
                .shadow(color: theme.keyShadow, radius: 14 - travel, y: 10 - travel * 0.8)

            // Top, slightly dished: darker towards its lower edge.
            Circle()
                .fill(RadialGradient(colors: topColors, center: UnitPoint(x: 0.5, y: 0.32), startRadius: 0, endRadius: size * 0.62)
                    .shadow(.inner(color: .black.opacity(theme.isDark ? 0.3 : 0.09), radius: 10, y: -5)))
                .overlay(Circle().strokeBorder(LinearGradient(colors: [.white.opacity(isOn ? 0.15 + 0.2 * level : (theme.isDark ? 0.16 : 1)), .clear],
                                                              startPoint: .top, endPoint: .center), lineWidth: 1.5))
                .overlay(Circle().strokeBorder(.black.opacity(theme.isDark ? 0.3 : 0.06), lineWidth: 0.5))
                .frame(width: size, height: size)
                .offset(y: travel)

            // The legend rides on the key top with exactly the same motion, and fades between
            // On and Off (both words are always laid out, so nothing re-centres).
            VStack(spacing: 10) {
                Image(systemName: "shield")
                    .font(.system(size: size * 0.19, weight: .regular))
                ZStack {
                    Text("On").opacity(isOn ? 1 : 0)
                    Text("Off").opacity(isOn ? 0 : 1)
                }
                .font(.system(size: size * 0.095, weight: .bold))
            }
            .foregroundStyle(legend)
            .animation(KeyMotion.light, value: isOn)
            .frame(width: size, height: size)
            .offset(y: travel)
            .animation(held ? KeyMotion.press : KeyMotion.release, value: travel)
        }
        .frame(width: size, height: size + skirtHeight, alignment: .top)
        .contentShape(Circle())
        .animation(KeyMotion.light, value: level)
        .animation(KeyMotion.light, value: isOn)
        .animation(held ? KeyMotion.press : KeyMotion.release, value: travel)
    }
}

// MARK: - Category keys

/// A square key that stays pressed down and lit while its category is on.
struct CategoryKey: View {
    let title: String
    let detail: String
    let symbol: String
    @Binding var isOn: Bool

    var body: some View {
        Button { isOn.toggle() } label: {
            CategoryKeyFace(title: title, detail: detail, symbol: symbol, isOn: isOn)
        }
        .buttonStyle(KeyPressStyle())
        .sensoryFeedback(KeyMotion.feedback, trigger: isOn)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }
}

private struct CategoryKeyFace: View {
    let title: String
    let detail: String
    let symbol: String
    let isOn: Bool

    @Environment(\.keyHeld) private var held
    @Environment(\.colorScheme) private var scheme

    private let skirtHeight: CGFloat = 6
    private var travel: CGFloat { held || isOn ? 4 : 0 }

    var body: some View {
        let theme = KeyTheme.of(scheme)
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        VStack(alignment: .leading, spacing: 2) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
            Spacer(minLength: 10)
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(detail)
                .font(.system(size: 11))
                .opacity(0.7)
                .lineLimit(1)
        }
        .foregroundStyle(isOn ? Color.white : theme.legend)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
        .animation(KeyMotion.light, value: isOn)
        // The legend rides on the key top with exactly the same motion.
        .offset(y: travel)
        .animation(held ? KeyMotion.press : KeyMotion.release, value: travel)
        .background(alignment: .top) {
            ZStack(alignment: .top) {
                // Skirt, fixed to the case.
                shape.fill(skirt(isOn ? theme.litSide : theme.raisedSide, dark: theme.isDark || isOn))
                    .offset(y: skirtHeight)
                    .shadow(color: isOn ? Keycap.glow.opacity(0.22 * theme.glowStrength) : theme.keyShadow,
                            radius: isOn ? 10 : 9 - travel, y: isOn ? 2 : 8 - travel)
                // Top.
                shape.fill((isOn ? AnyShapeStyle(Keycap.litTop) : AnyShapeStyle(theme.raisedTop))
                        .shadow(.inner(color: .black.opacity(theme.isDark ? 0.25 : 0.06), radius: 6, y: -3)))
                    .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(isOn ? 0.3 : (theme.isDark ? 0.14 : 1)), .clear],
                                                               startPoint: .top, endPoint: .center), lineWidth: 1))
                    .overlay(shape.strokeBorder(.black.opacity(theme.isDark ? 0.3 : 0.05), lineWidth: 0.5))
                    .offset(y: travel)
            }
            .animation(KeyMotion.light, value: isOn)
            .animation(held ? KeyMotion.press : KeyMotion.release, value: travel)
        }
        .padding(.bottom, skirtHeight)
        .contentShape(.rect(cornerRadius: 18))
    }
}

/// A dashed slot for an action rather than a switch.
struct DashedKey: View {
    let title: String
    let detail: String
    let action: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let theme = KeyTheme.of(scheme)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .medium))
                Spacer(minLength: 10)
                Text(title).font(.system(size: 14, weight: .bold))
                Text(detail).font(.system(size: 11)).opacity(0.6).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(theme.legend)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(theme.dashed, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
            .padding(.bottom, 6)
            .contentShape(.rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }
}

extension FilterCategory {
    /// Short name that fits on a key.
    var keyTitle: String {
        switch self {
        case .security: "Malware"
        default: title
        }
    }
}

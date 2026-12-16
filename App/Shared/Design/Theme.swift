import SwiftUI

// Colours and appearance of the keyboard look. The key views themselves are in Keycaps.swift.

enum Keycap {
    static let magenta = Color(hex: 0xE6007A)
    static let glow = Color(hex: 0xFF3D9A)
    static let litTop = LinearGradient(colors: [glow, magenta], startPoint: .top, endPoint: .bottom)
    /// The app's tint: button titles, links, the selected tab. Brand magenta is too dark on the dark
    /// chassis and too light on the light one for 4.5:1 text contrast, so it shifts per appearance.
    /// Keys, switches and fills behind white text (selected segment, Mac confirm buttons) keep `magenta`.
    static let accent = Color(light: 0xA8005A, dark: 0xFFADD6)
    /// Text that asks for attention without being an error (an extension switched off). 4.5:1 on rows.
    static let attention = Color(light: 0x8A5300, dark: 0xF2B45C)
}

/// Colours of the keyboard in dark (the original design) and light.
struct KeyTheme {
    let isDark: Bool
    let chassis: LinearGradient
    /// The top and bottom colours of `chassis`: behind bars that content scrolls under, such as a
    /// sheet's title and its buttons.
    let bar: Color
    let barBottom: Color
    let tray: Color
    let trayShadow: Double
    let raisedTop: LinearGradient
    let raisedSide: Color
    let litSide: Color
    let legend: Color
    let keyShadow: Color
    let chip: Color
    let chipSide: Color
    let dashed: Color
    /// Master key, off.
    let masterOff: [Color]
    /// Master key, on with almost nothing selected: the colours it dims towards.
    let masterDim: [Color]
    let masterDimSide: Color
    let masterDimLegend: Color
    let glowStrength: Double
    /// The Mac's screen tabs: a faint track, the selected tab raised on it.
    let tabText: Color
    let tabIdleOpacity: Double
    let tabSelected: Color
    let tabSelectedShadow: Color
    let tabTrack: Color
    /// An indicator light that is off, and dividers inside the tray.
    let ledOff: Color
    /// Small labels on the tray (4.5:1 against it).
    let readoutLabel: Color

    static let dark = KeyTheme(
        isDark: true,
        chassis: LinearGradient(colors: [Color(hex: 0x2E3138), Color(hex: 0x23262C)], startPoint: .top, endPoint: .bottom),
        bar: Color(hex: 0x2E3138), barBottom: Color(hex: 0x23262C),
        tray: Color(hex: 0x1A1C21), trayShadow: 0.6,
        raisedTop: LinearGradient(colors: [Color(hex: 0x4A4E58), Color(hex: 0x3C4048)], startPoint: .top, endPoint: .bottom),
        raisedSide: Color(hex: 0x15171B), litSide: Color(hex: 0x7A0041),
        legend: Color(hex: 0xE4E6EA), keyShadow: .black.opacity(0.4),
        chip: Color(hex: 0x3A3E47), chipSide: Color(hex: 0x17191D), dashed: .white.opacity(0.22),
        masterOff: [Color(hex: 0x555A64), Color(hex: 0x3C4048)],
        masterDim: [Color(hex: 0x5A4553), Color(hex: 0x43333D)],
        masterDimSide: Color(hex: 0x241A20), masterDimLegend: Color(hex: 0xC9AFC0),
        glowStrength: 1,
        tabText: .white, tabIdleOpacity: 0.62, tabSelected: .white.opacity(0.18), tabSelectedShadow: .clear,
        tabTrack: .white.opacity(0.06),
        ledOff: Color(hex: 0x4A4E57), readoutLabel: Color(hex: 0xA3A7AF))

    static let light = KeyTheme(
        isDark: false,
        chassis: LinearGradient(colors: [Color(hex: 0xEDEFF2), Color(hex: 0xE3E6EA)], startPoint: .top, endPoint: .bottom),
        bar: Color(hex: 0xEDEFF2), barBottom: Color(hex: 0xE3E6EA),
        tray: Color(hex: 0xD5D9DF), trayShadow: 0.18,
        raisedTop: LinearGradient(colors: [.white, Color(hex: 0xF0F2F5)], startPoint: .top, endPoint: .bottom),
        raisedSide: Color(hex: 0xC2C7D0), litSide: Color(hex: 0x9C0052),
        legend: Color(hex: 0x15181E), keyShadow: Color(hex: 0x15181E).opacity(0.12),
        chip: .white, chipSide: Color(hex: 0xC2C7D0), dashed: Color(hex: 0x15181E).opacity(0.25),
        masterOff: [.white, Color(hex: 0xEEF0F3)],
        masterDim: [Color(hex: 0xF4DCE8), Color(hex: 0xEAC4D6)],
        masterDimSide: Color(hex: 0xCDA4B8), masterDimLegend: Color(hex: 0x8A4A6A),
        glowStrength: 0.7,
        tabText: Color(hex: 0x15181E), tabIdleOpacity: 0.6, tabSelected: .white, tabSelectedShadow: .black.opacity(0.1),
        tabTrack: Color(hex: 0xD6DAE0).opacity(0.55),
        ledOff: Color(hex: 0xBCC2CB), readoutLabel: Color(hex: 0x4A4F58))

    static func of(_ scheme: ColorScheme) -> KeyTheme { scheme == .dark ? dark : light }
}

/// App-wide look: Dark is the original design.
enum AppAppearance: String, CaseIterable, Identifiable {
    case dark, light, system
    var id: Self { self }

    var title: String {
        switch self {
        case .dark: "Dark"
        case .light: "Light"
        case .system: "Match System"
        }
    }

    static let storageKey = "appearance"
}

extension View {
    /// Applies the app's appearance setting. On macOS it goes on the whole app instead of through
    /// `preferredColorScheme`: SwiftUI there pins the window to light or dark and doesn't unpin it
    /// when the preference goes back to nil, so Match System kept the previous look.
    func appAppearance(_ appearance: AppAppearance) -> some View {
        #if os(macOS)
        onChange(of: appearance, initial: true) { _, new in
            NSApp.appearance = switch new {
            case .dark: NSAppearance(named: .darkAqua)
            case .light: NSAppearance(named: .aqua)
            case .system: nil
            }
        }
        #else
        onChange(of: appearance, initial: true) { old, new in
            // Set on the window rather than through `preferredColorScheme`: SwiftUI then fades its
            // own colours while UIKit's bars and tab bar switch at once, so titles and tab labels
            // flash. One cross-fade of the whole window changes everything together.
            let style: UIUserInterfaceStyle = switch new {
            case .dark: .dark
            case .light: .light
            case .system: .unspecified
            }
            let windows = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap(\.windows)
            for window in windows where window.overrideUserInterfaceStyle != style {
                if old == new {
                    window.overrideUserInterfaceStyle = style
                } else {
                    UIView.transition(with: window, duration: 0.3, options: [.transitionCrossDissolve, .allowAnimatedContent]) {
                        window.overrideUserInterfaceStyle = style
                    }
                }
            }
        }
        #endif
    }
}

extension UserDefaults {
    /// Where app preferences live. The snapshot tool uses its own store so it never
    /// changes the real settings.
    nonisolated(unsafe) static let appSettings: UserDefaults = {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        if environment["BESTBLOCK_SNAPSHOT"] != nil || environment["BESTBLOCK_STORE_DEMO"] != nil {
            return UserDefaults(suiteName: "bestblock-snapshot") ?? .standard
        }
        #endif
        return .standard
    }()
}

private struct KeycapBackground: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(KeyTheme.of(scheme).chassis.ignoresSafeArea())
    }
}

extension View {
    /// The keyboard case behind a screen or sheet.
    func keycapBackground() -> some View { modifier(KeycapBackground()) }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// A colour that follows the appearance it's drawn in, including the app's own theme setting.
    init(light: UInt32, dark: UInt32) {
        #if os(macOS)
        self.init(nsColor: NSColor(name: nil) { appearance in
            NSColor(Color(hex: appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light))
        })
        #else
        self.init(uiColor: UIColor { traits in
            UIColor(Color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
        #endif
    }
}

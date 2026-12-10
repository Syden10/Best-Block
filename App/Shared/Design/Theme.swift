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
}

/// Colours of the keyboard in dark (the original design) and light.
struct KeyTheme {
    let isDark: Bool
    let chassis: LinearGradient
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

    static let dark = KeyTheme(
        isDark: true,
        chassis: LinearGradient(colors: [Color(hex: 0x2E3138), Color(hex: 0x23262C)], startPoint: .top, endPoint: .bottom),
        tray: Color(hex: 0x1A1C21), trayShadow: 0.6,
        raisedTop: LinearGradient(colors: [Color(hex: 0x4A4E58), Color(hex: 0x3C4048)], startPoint: .top, endPoint: .bottom),
        raisedSide: Color(hex: 0x15171B), litSide: Color(hex: 0x7A0041),
        legend: Color(hex: 0xE4E6EA), keyShadow: .black.opacity(0.4),
        chip: Color(hex: 0x3A3E47), chipSide: Color(hex: 0x17191D), dashed: .white.opacity(0.22),
        masterOff: [Color(hex: 0x555A64), Color(hex: 0x3C4048)],
        masterDim: [Color(hex: 0x5A4553), Color(hex: 0x43333D)],
        masterDimSide: Color(hex: 0x241A20), masterDimLegend: Color(hex: 0xC9AFC0),
        glowStrength: 1)

    static let light = KeyTheme(
        isDark: false,
        chassis: LinearGradient(colors: [Color(hex: 0xEDEFF2), Color(hex: 0xE3E6EA)], startPoint: .top, endPoint: .bottom),
        tray: Color(hex: 0xD5D9DF), trayShadow: 0.18,
        raisedTop: LinearGradient(colors: [.white, Color(hex: 0xF0F2F5)], startPoint: .top, endPoint: .bottom),
        raisedSide: Color(hex: 0xC2C7D0), litSide: Color(hex: 0x9C0052),
        legend: Color(hex: 0x15181E), keyShadow: Color(hex: 0x15181E).opacity(0.12),
        chip: .white, chipSide: Color(hex: 0xC2C7D0), dashed: Color(hex: 0x15181E).opacity(0.25),
        masterOff: [.white, Color(hex: 0xEEF0F3)],
        masterDim: [Color(hex: 0xF4DCE8), Color(hex: 0xEAC4D6)],
        masterDimSide: Color(hex: 0xCDA4B8), masterDimLegend: Color(hex: 0x8A4A6A),
        glowStrength: 0.7)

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

    var colorScheme: ColorScheme? {
        switch self {
        case .dark: .dark
        case .light: .light
        case .system: nil
        }
    }

    static let storageKey = "appearance"
}

extension View {
    /// Done, Add: macOS fills them with the tint behind white text, so they keep brand magenta.
    /// iOS draws them as tinted text on glass, so they keep the readable accent.
    func confirmButtonTint() -> some View {
        #if os(macOS)
        tint(Keycap.magenta)
        #else
        self
        #endif
    }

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
        preferredColorScheme(appearance.colorScheme)
        #endif
    }
}

extension UserDefaults {
    /// Where app preferences live. The snapshot tool uses its own store so it never
    /// changes the real settings.
    nonisolated(unsafe) static let appSettings: UserDefaults = {
        #if DEBUG && os(macOS)
        if ProcessInfo.processInfo.environment["BESTBLOCK_SNAPSHOT"] == "1" {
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

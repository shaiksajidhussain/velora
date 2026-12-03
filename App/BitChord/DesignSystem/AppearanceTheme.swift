import BitChordCore
import SwiftUI
import Theming

/// An sRGB colour as plain numbers, so theme resolution stays pure and testable.
struct RGB: Hashable, Sendable {
    var r: Double
    var g: Double
    var b: Double

    init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    init(hex: UInt32) {
        self.init(r: Double((hex >> 16) & 0xFF) / 255, g: Double((hex >> 8) & 0xFF) / 255, b: Double(hex & 0xFF) / 255)
    }

    init?(hexString: String) {
        let s = hexString.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(hex: v)
    }

    init(_ color: ThemeColor) {
        self.init(r: color.red, g: color.green, b: color.blue)
    }

    var hexString: String {
        String(format: "#%02X%02X%02X", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
    }

    var luminance: Double { 0.2126 * r + 0.7152 * g + 0.0722 * b }
    var color: Color { Color(.sRGB, red: r, green: g, blue: b) }

    func scaled(_ f: Double, lift: Double = 0) -> RGB {
        RGB(r: min(1, r * f + lift), g: min(1, g * f + lift), b: min(1, b * f + lift))
    }
}

/// The resolved colours around the content. Players always render dark over artwork; themes
/// shape everything around them.
struct AppearanceTheme: Equatable, Sendable {
    enum Scheme: Sendable { case system, light, dark }

    var id: ThemeID
    var scheme: Scheme
    var canvas: RGB
    var elevated: RGB
    var accent: RGB

    /// The resolved palette's own lightness. For System this is the variant it was resolved for;
    /// views that draw System should read the colour scheme instead (or use the colours below,
    /// which adapt by themselves).
    var isDark: Bool { canvas.luminance < 0.5 }
    /// System's colours adapt to the window's light or dark appearance by themselves, so nothing
    /// above the screens has to read the colour scheme to resolve them.
    var followsSystem: Bool { scheme == .system }
    var canvasColor: Color { followsSystem ? Self.dynamic(Self.light.canvas, Self.dark.canvas) : canvas.color }
    var elevatedColor: Color { followsSystem ? Self.dynamic(Self.light.elevated, Self.dark.elevated) : elevated.color }
    var accentColor: Color { followsSystem ? Self.dynamic(Self.light.accent, Self.dark.accent) : accent.color }
    /// A hairline that reads on the canvas.
    var hairline: Color {
        followsSystem ? Color(uiColor: .separator) : (isDark ? .white.opacity(0.12) : .black.opacity(0.1))
    }

    private static func dynamic(_ light: RGB, _ dark: RGB) -> Color {
        Color(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.r, green: c.g, blue: c.b, alpha: 1)
        })
    }

    /// The scheme to pin on the window, or nil to follow `fallback` (the Theme setting).
    func colorScheme(fallback: ColorScheme?) -> ColorScheme? {
        switch scheme {
        case .system: fallback
        case .light: .light
        case .dark: .dark
        }
    }

    static let defaultAccent = RGB(hex: 0xFFB547)

    private static func dark(_ id: ThemeID, _ canvas: UInt32, _ elevated: UInt32, _ accent: UInt32) -> AppearanceTheme {
        AppearanceTheme(id: id, scheme: .dark, canvas: RGB(hex: canvas), elevated: RGB(hex: elevated), accent: RGB(hex: accent))
    }

    private static func light(_ id: ThemeID, _ canvas: UInt32, _ elevated: UInt32, _ accent: UInt32) -> AppearanceTheme {
        AppearanceTheme(id: id, scheme: .light, canvas: RGB(hex: canvas), elevated: RGB(hex: elevated), accent: RGB(hex: accent))
    }

    static let dark = dark(.dark, 0x0A0A0C, 0x17171B, 0xFFB547)
    static let light = light(.light, 0xF6F5F2, 0xFFFFFF, 0xC2410C)

    /// Pure resolution, so the whole matrix is unit-testable.
    /// - Parameters:
    ///   - systemIsDark: whether the window currently renders dark (for `system`).
    ///   - artwork: the playing item's palette, for `adaptive`; nil falls back to Dark.
    static func resolve(_ id: ThemeID, systemIsDark: Bool, customAccent: RGB? = nil, artwork: ArtworkPalette? = nil) -> AppearanceTheme {
        switch id {
        case .system:
            var t = systemIsDark ? dark : light
            t.id = .system
            t.scheme = .system // never pin: keep following the Theme setting
            return t
        case .light: return light
        case .dark: return dark
        case .oled: return dark(.oled, 0x000000, 0x0E0E10, 0xFFB547)
        case .adaptive:
            guard let artwork else {
                var t = dark
                t.id = .adaptive
                return t
            }
            let base = RGB(artwork.background)
            return AppearanceTheme(id: .adaptive, scheme: .dark, canvas: base.scaled(0.55),
                                   elevated: base.scaled(0.9, lift: 0.04), accent: RGB(artwork.accent))
        case .midnight: return dark(.midnight, 0x060B18, 0x101A33, 0x7AA7FF)
        case .amethyst: return dark(.amethyst, 0x0D0716, 0x1B112B, 0xBF94FF)
        case .crimson: return dark(.crimson, 0x120609, 0x241017, 0xFF4D6D)
        case .ocean: return dark(.ocean, 0x03121A, 0x0B2331, 0x3FD0E0)
        case .emerald: return dark(.emerald, 0x04120C, 0x0C231A, 0x4ADE9A)
        case .frost: return light(.frost, 0xEDF2F6, 0xFFFFFF, 0x2F6FB0)
        case .sunset: return dark(.sunset, 0x170A0A, 0x2A1514, 0xFF7A59)
        case .obsidian: return dark(.obsidian, 0x0B0B0B, 0x1A1A1C, 0xC9C9D1)
        // The Phase 3 experiences' themes.
        case .pureLiquid: return dark(.pureLiquid, 0x080B10, 0x151B25, 0x9ED8FF)
        case .auroraFlow: return dark(.auroraFlow, 0x060914, 0x111A30, 0x6EE7B7)
        case .livingCinema: return dark(.livingCinema, 0x0C0906, 0x1D1711, 0xF5C46B)
        case .liquidChrome: return dark(.liquidChrome, 0x131518, 0x22252B, 0xB8C7DA)
        case .nebulaGlass: return dark(.nebulaGlass, 0x0A0616, 0x1B1131, 0xF472B6)
        case .liquidEmerald: return dark(.liquidEmerald, 0x021713, 0x0A2C25, 0x2DD4BF)
        case .spatialGlass: return light(.spatialGlass, 0xE8EBF2, 0xFFFFFF, 0x5E5CE6)
        case .crimsonEclipse: return dark(.crimsonEclipse, 0x050304, 0x170A0D, 0xE11D2E)
        case .custom:
            var t = dark
            t.id = .custom
            t.accent = customAccent ?? defaultAccent
            return t
        }
    }
}

extension EnvironmentValues {
    // Views outside `appearanceRoot` (previews, hosts in tests) follow the system rather than a fixed dark
    // canvas, which drew a dark page under a light window.
    @Entry var appearanceTheme: AppearanceTheme = .resolve(.system, systemIsDark: false)
    @Entry var glassIntensity: GlassIntensity = .standard
    @Entry var motionIntensity: MotionIntensity = .balanced
}

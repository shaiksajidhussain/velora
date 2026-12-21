import Foundation
import Theming
import SwiftUI

// Custom Theme Studio's model (Phase 5): a theme the person builds, stored as plain values and
// resolved by the one appearance engine (AppearanceTheme.resolve(.studio, …)). Nothing here draws
// on a clock: every fill is a still gradient, drawn once.

/// One colour stop of a custom fill: a colour and where it sits (0…1).
struct ThemeStop: Codable, Hashable, Sendable, Identifiable {
    var id = UUID()
    var hex: String
    var location: Double

    var rgb: RGB { RGB(hexString: hex) ?? RGB(hex: 0x000000) }

    enum CodingKeys: String, CodingKey { case hex, location }
    init(hex: String, location: Double) {
        self.hex = hex
        self.location = location
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        hex = try c.decode(String.self, forKey: .hex)
        location = try c.decode(Double.self, forKey: .location)
    }
}

/// How the canvas is filled.
enum ThemeFillKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case solid, linear, radial, mesh
    var id: String { rawValue }
    var title: String {
        switch self {
        case .solid: "Solid"
        case .linear: "Linear"
        case .radial: "Radial"
        case .mesh: "Mesh"
        }
    }
}

/// Which text colour the theme pins: worked out from the canvas, or fixed.
enum ThemeTextContrast: String, Codable, CaseIterable, Identifiable, Sendable {
    case automatic, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .automatic: "Automatic"
        case .light: "Light text"
        case .dark: "Dark text"
        }
    }
}

/// A theme the person made. Every colour is a HEX string so a theme exports as readable JSON.
struct CustomTheme: Codable, Hashable, Sendable, Identifiable {
    static let stopRange = 2...5
    static let cornerRange: ClosedRange<Double> = 6...32
    static let schemaVersion = 1

    var id = UUID()
    var name: String
    var fill: ThemeFillKind
    var stops: [ThemeStop]
    /// The linear gradient's direction, in degrees (0 = left to right, 90 = top to bottom).
    var angle: Double
    /// The radial gradient's centre, 0…1 in each axis.
    var centerX: Double
    var centerY: Double
    var accent: String
    var card: String
    var surface: String
    var primaryText: String
    var secondaryText: String
    /// How solid the glass surfaces and cards are, 0 (clear) … 1 (opaque).
    var glassOpacity: Double
    /// How strong card borders are, 0…1.
    var borderIntensity: Double
    var cornerRadius: Double
    var contrast: ThemeTextContrast

    /// The colour a page reads as: the stops' average, which sets the light or dark scheme.
    var canvas: RGB {
        let colours = stops.map(\.rgb)
        guard !colours.isEmpty else { return RGB(hex: 0x000000) }
        let n = Double(colours.count)
        return RGB(r: colours.map(\.r).reduce(0, +) / n, g: colours.map(\.g).reduce(0, +) / n, b: colours.map(\.b).reduce(0, +) / n)
    }

    /// Dark text on light canvases, light text on dark ones, unless pinned.
    var isDark: Bool {
        switch contrast {
        case .automatic: canvas.luminance < 0.5
        case .light: true
        case .dark: false
        }
    }

    /// Keeps the values in range (an imported file may not).
    func sanitised() -> CustomTheme {
        var t = self
        t.name = String(t.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        if t.name.isEmpty { t.name = "My Theme" }
        t.stops = Array(t.stops.filter { RGB(hexString: $0.hex) != nil }.prefix(Self.stopRange.upperBound))
        while t.stops.count < Self.stopRange.lowerBound { t.stops.append(ThemeStop(hex: "#101014", location: 1)) }
        for i in t.stops.indices { t.stops[i].location = min(max(t.stops[i].location, 0), 1) }
        t.stops.sort { $0.location < $1.location }
        for keyPath in [\CustomTheme.accent, \.card, \.surface, \.primaryText, \.secondaryText] where RGB(hexString: t[keyPath: keyPath]) == nil {
            t[keyPath: keyPath] = "#888888"
        }
        t.angle = t.angle.truncatingRemainder(dividingBy: 360)
        t.centerX = min(max(t.centerX, 0), 1)
        t.centerY = min(max(t.centerY, 0), 1)
        t.glassOpacity = min(max(t.glassOpacity, 0), 1)
        t.borderIntensity = min(max(t.borderIntensity, 0), 1)
        t.cornerRadius = min(max(t.cornerRadius, Self.cornerRange.lowerBound), Self.cornerRange.upperBound)
        return t
    }

    /// A copy with a new identity and name.
    func duplicated(named: String? = nil) -> CustomTheme {
        var copy = self
        copy.id = UUID()
        copy.name = named ?? "\(name) Copy"
        for i in copy.stops.indices { copy.stops[i].id = UUID() }
        return copy
    }
}

// MARK: - Drawing

extension CustomTheme {
    /// The canvas fill, drawn once. Mesh is a 3×3 still mesh from the stops (iOS 18+; a linear
    /// gradient before that).
    @ViewBuilder
    var fillView: some View {
        let gradient = Gradient(stops: stops.map { Gradient.Stop(color: $0.rgb.color, location: $0.location) })
        switch fill {
        case .solid:
            (stops.first?.rgb ?? canvas).color
        case .linear:
            let radians = angle * .pi / 180
            let dx = cos(radians) / 2, dy = sin(radians) / 2
            LinearGradient(gradient: gradient, startPoint: UnitPoint(x: 0.5 - dx, y: 0.5 - dy), endPoint: UnitPoint(x: 0.5 + dx, y: 0.5 + dy))
        case .radial:
            GeometryReader { proxy in
                RadialGradient(gradient: gradient, center: UnitPoint(x: centerX, y: centerY), startRadius: 0,
                               endRadius: max(proxy.size.width, proxy.size.height))
            }
        case .mesh:
            if #available(iOS 18.0, *) {
                let colours = stops.map(\.rgb.color)
                let pick = { (i: Int) in colours[i % max(colours.count, 1)] }
                MeshGradient(width: 3, height: 3, points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], [Float(centerX), Float(centerY)], [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1],
                ], colors: [pick(0), pick(1), pick(2), pick(3), pick(4), pick(0), pick(2), pick(1), pick(3)])
                .drawingGroup()
            } else {
                LinearGradient(gradient: gradient, startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
    }
}

// MARK: - Templates

extension CustomTheme {
    private static func make(_ name: String, _ fill: ThemeFillKind, _ stops: [(String, Double)], angle: Double = 90,
                             accent: String, card: String, surface: String, text: String, secondary: String,
                             glass: Double = 0.7, border: Double = 0.3, corner: Double = 18) -> CustomTheme {
        CustomTheme(name: name, fill: fill, stops: stops.map { ThemeStop(hex: $0.0, location: $0.1) }, angle: angle,
                    centerX: 0.5, centerY: 0.2, accent: accent, card: card, surface: surface, primaryText: text,
                    secondaryText: secondary, glassOpacity: glass, borderIntensity: border, cornerRadius: corner, contrast: .automatic)
    }

    /// The eight starter templates: copied, never edited in place.
    static let templates: [CustomTheme] = [
        make("Midnight Aurora", .mesh, [("#070B1A", 0), ("#123047", 0.35), ("#1E5A5A", 0.6), ("#2A1B4D", 1)],
             accent: "#7EE8C8", card: "#131A2B", surface: "#0E1424", text: "#F2F5FF", secondary: "#9AA6C4"),
        make("Rose Silk", .linear, [("#FBEFF1", 0), ("#F3D9DF", 1)], angle: 120,
             accent: "#A3385A", card: "#FFFFFF", surface: "#FFF7F8", text: "#2B1A1F", secondary: "#7A5A63", glass: 0.8, border: 0.2, corner: 22),
        make("Ocean Depth", .linear, [("#021826", 0), ("#063A52", 0.6), ("#0B5068", 1)], angle: 90,
             accent: "#4FD4E8", card: "#0A2A3A", surface: "#062030", text: "#EAF8FC", secondary: "#8FB9C8"),
        make("Champagne", .radial, [("#FFF8EC", 0), ("#F1E2C6", 1)],
             accent: "#8A6420", card: "#FFFDF8", surface: "#FBF3E4", text: "#2A2214", secondary: "#7B6A4C", glass: 0.85, border: 0.25, corner: 16),
        make("Obsidian", .solid, [("#0A0A0B", 0), ("#0A0A0B", 1)],
             accent: "#E6E6E6", card: "#151517", surface: "#101012", text: "#F5F5F5", secondary: "#8C8C92", glass: 0.6, border: 0.4, corner: 12),
        make("Emerald Mist", .linear, [("#EAF5EF", 0), ("#D4EBDD", 1)], angle: 60,
             accent: "#1E6B47", card: "#FFFFFF", surface: "#F3FAF6", text: "#11271B", secondary: "#557063", glass: 0.8, border: 0.2, corner: 20),
        make("Cherry Noir", .radial, [("#2A0A12", 0), ("#0D0407", 1)],
             accent: "#FF5A7A", card: "#1E0A10", surface: "#16070C", text: "#FFF0F3", secondary: "#C08A96"),
        make("Arctic Frost", .linear, [("#F4F8FB", 0), ("#DDE8F0", 1)], angle: 100,
             accent: "#245C8A", card: "#FFFFFF", surface: "#F7FAFC", text: "#0F1D29", secondary: "#5A6E7E", glass: 0.85, border: 0.2, corner: 18),
    ]

    /// A theme from the playing cover's colours: its palette, as the person hears it now.
    static func fromArtwork(_ palette: ArtworkPalette, name: String = "From Artwork") -> CustomTheme {
        let base = RGB(palette.background)
        let dark = base.luminance < 0.5
        return CustomTheme(name: name, fill: .linear,
                           stops: [ThemeStop(hex: base.scaled(0.55).hexString, location: 0),
                                   ThemeStop(hex: RGB(palette.wash).scaled(0.6).hexString, location: 0.6),
                                   ThemeStop(hex: base.scaled(0.35).hexString, location: 1)],
                           angle: 90, centerX: 0.5, centerY: 0.2,
                           accent: RGB(palette.accent).hexString,
                           card: base.scaled(0.8, lift: 0.04).hexString, surface: base.scaled(0.65, lift: 0.02).hexString,
                           primaryText: dark ? "#FFFFFF" : "#111111", secondaryText: dark ? "#C8C8CC" : "#555555",
                           glassOpacity: 0.7, borderIntensity: 0.3, cornerRadius: 18, contrast: .light)
    }
}

// MARK: - Import and export

/// The file a theme or a pack travels in: versioned JSON.
struct AppearanceArchive: Codable, Sendable {
    var kind: String
    var version: Int
    var themes: [CustomTheme]
    var packs: [CustomPack]

    static func encode(themes: [CustomTheme] = [], packs: [CustomPack] = []) -> Data {
        let archive = AppearanceArchive(kind: "velora.appearance", version: CustomTheme.schemaVersion, themes: themes, packs: packs)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? encoder.encode(archive)) ?? Data()
    }

    enum ImportError: LocalizedError {
        case unreadable, wrongKind, newerVersion
        var errorDescription: String? {
            switch self {
            case .unreadable: "That file isn't a VELORA appearance file."
            case .wrongKind: "That file isn't a VELORA appearance file."
            case .newerVersion: "That file was made by a newer VELORA."
            }
        }
    }

    /// Reads a file, giving every theme and pack a new identity so nothing already saved is replaced.
    static func decode(_ data: Data) throws -> AppearanceArchive {
        guard let archive = try? JSONDecoder().decode(AppearanceArchive.self, from: data) else { throw ImportError.unreadable }
        guard archive.kind == "velora.appearance" else { throw ImportError.wrongKind }
        guard archive.version <= CustomTheme.schemaVersion else { throw ImportError.newerVersion }
        var out = archive
        var newIDs: [UUID: UUID] = [:]
        out.themes = archive.themes.map { theme in
            var t = theme.sanitised()
            let fresh = UUID()
            newIDs[theme.id] = fresh
            t.id = fresh
            return t
        }
        out.packs = archive.packs.map { pack in
            var p = pack.sanitised()
            p.id = UUID()
            if let old = p.customTheme { p.customTheme = newIDs[old] }
            return p
        }
        return out
    }
}

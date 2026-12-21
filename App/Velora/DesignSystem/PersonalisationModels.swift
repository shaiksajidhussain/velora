import Foundation
import SwiftUI

// Phase 5's personalisation choices: progress bar, player controls, artwork presentation, the mini
// player and the day/night schedule. Plain values, stored by AppearanceStore like every other
// appearance choice. None of them touches playback, and none runs a clock of its own.

// MARK: - Progress Bar Studio

/// How the playback position is drawn. Wave and Spectrum are fixed shapes, never a reading of the
/// audio: the shape is decoration, the fill is the position.
enum ProgressStyle: String, CaseIterable, Identifiable, Sendable, Codable {
    case classic, thinLine, wave, spectrum, capsule, dots, segmented, circular, silkCurve

    /// Thin Line is the player's original hairline: the default, so nothing changes unasked.
    static let `default` = ProgressStyle.thinLine
    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: "Classic Slider"
        case .thinLine: "Thin Line"
        case .wave: "Wave"
        case .spectrum: "Spectrum"
        case .capsule: "Capsule"
        case .dots: "Dots"
        case .segmented: "Segmented"
        case .circular: "Circular"
        case .silkCurve: "Silk Curve"
        }
    }

    var summary: String {
        switch self {
        case .classic: "The standard track with a round handle."
        case .thinLine: "A hairline that thickens while you drag."
        case .wave: "A still wave. A decorative shape, not the song's audio."
        case .spectrum: "Fixed bars. A decorative pattern, not an audio analysis."
        case .capsule: "A thick, rounded pill that fills as the song plays."
        case .dots: "A row of dots that light up as the song plays."
        case .segmented: "Ten segments, filled one by one."
        case .circular: "A ring with the time in its middle. Drag around it to seek."
        case .silkCurve: "A gentle curve across the screen."
        }
    }

    /// Wave and Spectrum are decorative, and say so wherever they're offered.
    var isDecorativeShape: Bool { self == .wave || self == .spectrum }
    /// Thickness doesn't apply to these styles.
    var takesThickness: Bool { self != .dots && self != .circular }
}

/// What the time labels under the bar show.
enum ProgressTimeLabels: String, CaseIterable, Identifiable, Sendable, Codable {
    case elapsedAndRemaining, elapsedAndTotal, hidden
    var id: String { rawValue }
    var title: String {
        switch self {
        case .elapsedAndTotal: "Elapsed and total"
        case .elapsedAndRemaining: "Elapsed and remaining"
        case .hidden: "Hidden"
        }
    }
}

/// The progress bar's options, stored as one value.
struct ProgressOptions: Codable, Hashable, Sendable {
    static let thicknessRange: ClosedRange<Double> = 2...12

    var style: ProgressStyle = .default
    /// Thin Line draws this plus 2 at rest (so the default is the original 7 pt hairline).
    var thickness: Double = 5
    var showsThumb = true
    var timeLabels: ProgressTimeLabels = .elapsedAndRemaining
    /// A HEX accent, or nil to use the theme's.
    var accentHex: String?

    var accent: Color? { accentHex.flatMap(RGB.init(hexString:))?.color }

    init() {}

    /// Every field optional on the way in: a value saved by an older build, or typed as a launch
    /// argument (`-appearance.progress '{"style":"wave"}'`), fills the rest from the defaults.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = ProgressOptions()
        style = (try? c.decodeIfPresent(ProgressStyle.self, forKey: .style)) ?? d.style
        thickness = (try? c.decodeIfPresent(Double.self, forKey: .thickness)) ?? d.thickness
        showsThumb = (try? c.decodeIfPresent(Bool.self, forKey: .showsThumb)) ?? d.showsThumb
        timeLabels = (try? c.decodeIfPresent(ProgressTimeLabels.self, forKey: .timeLabels)) ?? d.timeLabels
        accentHex = try? c.decodeIfPresent(String.self, forKey: .accentHex)
    }

    func sanitised() -> ProgressOptions {
        var o = self
        o.thickness = min(max(o.thickness, Self.thicknessRange.lowerBound), Self.thicknessRange.upperBound)
        if let hex = o.accentHex, RGB(hexString: hex) == nil { o.accentHex = nil }
        return o
    }
}

// MARK: - Player Control Studio

/// How the transport buttons are drawn.
enum ControlStyle: String, CaseIterable, Identifiable, Sendable, Codable {
    case classic, minimal, circular, glass, softTouch, compact
    static let `default` = ControlStyle.classic
    var id: String { rawValue }
    var title: String {
        switch self {
        case .classic: "Classic"
        case .minimal: "Minimal"
        case .circular: "Circular"
        case .glass: "Glass"
        case .softTouch: "Soft Touch"
        case .compact: "Compact"
        }
    }
    var summary: String {
        switch self {
        case .classic: "Bare symbols with a solid play button."
        case .minimal: "Thin symbols only, no shapes behind them."
        case .circular: "Every key in an outlined circle."
        case .glass: "Every key on a glass disc."
        case .softTouch: "Sculpted keys with soft shadows."
        case .compact: "Smaller keys in a tighter row."
        }
    }
}

/// How much room the deck takes.
enum ControlDensity: String, CaseIterable, Identifiable, Sendable, Codable {
    case automatic, compact, spacious
    var id: String { rawValue }
    var title: String {
        switch self {
        case .automatic: "Layout default"
        case .compact: "Compact"
        case .spacious: "Spacious"
        }
    }
}

/// The artwork's shape on the player.
enum ArtworkPresentation: String, CaseIterable, Identifiable, Sendable, Codable {
    case automatic, square, rounded, circular, fullBleed, framed
    var id: String { rawValue }
    var title: String {
        switch self {
        case .automatic: "Layout default"
        case .square: "Square"
        case .rounded: "Rounded"
        case .circular: "Circular"
        case .fullBleed: "Full Bleed"
        case .framed: "Framed"
        }
    }

    /// Why this presentation can't be used with `style`, or nil when it can. The layouts whose
    /// composition is the artwork's shape (the record, the orbit, the banner) keep it.
    func incompatibility(with style: PlayerStyle) -> String? {
        guard self != .automatic else { return nil }
        if let fixed = style.fixedArtwork { return "\(style.title) is built around \(fixed), so its artwork shape can't change." }
        if self == .fullBleed, !style.allowsFullBleed { return "\(style.title) sets the artwork smaller than the screen, so it can't go full bleed." }
        return nil
    }
}

/// How the mini player is drawn.
enum MiniPlayerStyle: String, CaseIterable, Identifiable, Sendable, Codable {
    case liquidGlass, capsule, edgeToEdge, artworkTinted, promptLine, segmentBar, statusLine, titleBar,
         discPill, stickerBar
    static let `default` = MiniPlayerStyle.liquidGlass
    static let lineStyles: [MiniPlayerStyle] = [.discPill, .stickerBar]
    var line: DesignLine? { DesignLine.allCases.first { $0.miniPlayer == self } }
    var id: String { rawValue }
    var title: String {
        switch self {
        case .discPill, .stickerBar: ["Disc Pill", "Sticker Bar"][Self.lineStyles.firstIndex(of: self) ?? 0]
        case .liquidGlass: "Native Liquid Glass"
        case .capsule: "Compact Capsule"
        case .edgeToEdge: "Edge to Edge"
        case .artworkTinted: "Artwork Tinted"
        case .promptLine: "Prompt Line"
        case .segmentBar: "Segment Bar"
        case .statusLine: "Status Line"
        case .titleBar: "Title-bar Window"
        }
    }
    var summary: String {
        switch self {
        case .discPill, .stickerBar: "The " + (line?.title ?? "") + " bar."
        case .liquidGlass: "The system's glass bar above the tabs."
        case .capsule: "A small floating pill with the cover and play button."
        case .edgeToEdge: "A full-width bar on a solid surface."
        case .artworkTinted: "A solid bar in the playing cover's colour."
        case .promptLine: "A green command line in a thin box."
        case .segmentBar: "An amber panel with a bar of square segments."
        case .statusLine: "One quiet line of plain text, like an editor's status bar."
        case .titleBar: "A small desktop window with a hard shadow."
        }
    }
}

// MARK: - Day and night

/// Switches between two themes at fixed times of day.
struct ThemeSchedule: Codable, Hashable, Sendable {
    var enabled = false
    var dayTheme: String = ThemeID.light.rawValue
    var nightTheme: String = ThemeID.dark.rawValue
    /// Minutes after midnight.
    var dayStarts = 7 * 60
    var nightStarts = 20 * 60

    /// Whether `minute` (after midnight) falls in the day period.
    func isDay(at minute: Int) -> Bool {
        if dayStarts == nightStarts { return true }
        if dayStarts < nightStarts { return minute >= dayStarts && minute < nightStarts }
        return minute >= dayStarts || minute < nightStarts
    }

    /// The stored theme value for `date`.
    func themeValue(at date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return isDay(at: (parts.hour ?? 0) * 60 + (parts.minute ?? 0)) ? dayTheme : nightTheme
    }

    /// The next moment the period changes after `date`, so a timer can wait for exactly that.
    func nextChange(after date: Date, calendar: Calendar = .current) -> Date {
        let candidates = [dayStarts, nightStarts].compactMap { minutes in
            calendar.nextDate(after: date, matching: DateComponents(hour: minutes / 60, minute: minutes % 60), matchingPolicy: .nextTime)
        }
        return candidates.min() ?? date.addingTimeInterval(3600)
    }
}

// MARK: - Custom Experience Packs

/// A look the person saved: every appearance part, as stored values (so a pack made by a newer
/// build still opens, falling back on what it doesn't know).
struct CustomPack: Codable, Hashable, Sendable, Identifiable {
    var id = UUID()
    var name: String
    var theme: String
    /// The custom theme the pack uses when `theme` is the studio theme.
    var customTheme: UUID?
    var background: String
    var home: String
    var library: String
    var player: String
    var progress: ProgressOptions
    var controls: String
    var density: String
    var miniPlayer: String
    var artwork: String
    var glass: String
    /// Font Studio and Lyrics Style Studio (nil in packs made before them: those leave them alone).
    var fonts: FontOptions?
    var lyrics: LyricsOptions?
    /// Lock Screen Studio (nil in packs made before it: those leave the lock screen alone).
    var lockScreen: LockScreenOptions?

    func sanitised() -> CustomPack {
        var p = self
        p.name = String(p.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        if p.name.isEmpty { p.name = "My Pack" }
        p.progress = p.progress.sanitised()
        p.fonts = p.fonts?.sanitised()
        p.lyrics = p.lyrics?.sanitised()
        return p
    }

    func duplicated() -> CustomPack {
        var copy = self
        copy.id = UUID()
        copy.name = "\(name) Copy"
        return copy
    }
}

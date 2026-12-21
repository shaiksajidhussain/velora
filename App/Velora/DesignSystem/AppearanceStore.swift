import Foundation
import Observation
import SwiftUI

/// The user's appearance choices, persisted in UserDefaults under `appearance.*`.
///
/// Kept apart from `AppSettings` on purpose: this is presentation only, so the redesign never
/// writes to the settings that drive playback, accounts or sync, and a settings backup made by
/// the original app stays compatible.
@MainActor
@Observable
final class AppearanceStore {
    static let shared = AppearanceStore()

    enum Key {
        static let theme = "appearance.theme"
        static let customAccent = "appearance.customAccent"
        static let homeStyle = "appearance.homeStyle"
        static let playerStyle = "appearance.playerStyle"
        static let libraryAppearance = "appearance.libraryAppearance"
        static let motionIntensity = "appearance.motionIntensity"
        static let glassIntensity = "appearance.glassIntensity"
        static let livingLyrics = "appearance.livingLyrics"
        static let adaptiveBackgrounds = "appearance.adaptiveBackgrounds"
        static let layoutColors = "appearance.layoutColors"
        static let background = "appearance.background"
        static let backgroundCustomColors = "appearance.backgroundCustomColors"
        static let backgroundBrightness = "appearance.backgroundBrightness"
        static let backgroundIntensity = "appearance.backgroundIntensity"
        static let experience = "appearance.experience"
        static let playerBackdropIntensity = "appearance.playerBackdropIntensity"
        static let liquidity = "appearance.liquidity"
        // Phase 5.
        static let progress = "appearance.progress"
        static let controlStyle = "appearance.controlStyle"
        static let controlDensity = "appearance.controlDensity"
        static let artworkPresentation = "appearance.artworkPresentation"
        static let miniPlayerStyle = "appearance.miniPlayerStyle"
        static let vinylTurns = "appearance.vinylTurns"
        static let motionObjects = "appearance.motionObjects"
        static let customThemes = "appearance.customThemes"
        static let customTheme = "appearance.customTheme"
        static let customPacks = "appearance.customPacks"
        static let customPack = "appearance.customPack"
        static let schedule = "appearance.themeSchedule"
        static let lowPowerOLED = "appearance.lowPowerOLED"
        // Font Studio and Lyrics Style Studio.
        static let fonts = "appearance.fonts"
        static let lyrics = "appearance.lyrics"
        static let homeStudio = "appearance.homeStudio"
        // Lock Screen Studio.
        static let lockScreen = "appearance.lockScreen"
        static let terminal = "appearance.terminal"

        /// Settings retired in Phase 4 with the moving visuals (the visual presets, their render
        /// quality, Living Cover's drift and the background speed). Removed from storage on launch.
        static let retired = ["appearance.visualPreset", "appearance.renderQuality", "appearance.livingCover", "appearance.backgroundSpeed"]
    }

    @ObservationIgnored private let defaults: UserDefaults

    var theme: ThemeID { didSet { save(theme.rawValue, Key.theme) } }
    var customAccent: RGB { didSet { save(customAccent.hexString, Key.customAccent) } }
    var homeStyle: HomeStyle {
        didSet {
            save(homeStyle.rawValue, Key.homeStyle)
            // Picking a layout puts it on Home: the custom Home steps aside.
            if homeStudio.enabled { homeStudio.enabled = false }
        }
    }
    /// Home Studio: the listener's own Home, section by section. On, it replaces the layout's feed.
    var homeStudio: HomeStudioConfig { didSet { saveJSON(homeStudio, Key.homeStudio) } }
    var playerStyle: PlayerStyle { didSet { save(playerStyle.rawValue, Key.playerStyle) } }
    /// The Library has one layout (Standard): the others are retired, so whatever a pack, a preset
    /// or an old setting asks for lands back on it.
    var libraryAppearance: LibraryAppearance {
        didSet {
            if libraryAppearance != .standard { libraryAppearance = .standard }
            save(libraryAppearance.rawValue, Key.libraryAppearance)
        }
    }
    var motionIntensity: MotionIntensity { didSet { save(motionIntensity.rawValue, Key.motionIntensity) } }
    var glassIntensity: GlassIntensity { didSet { save(glassIntensity.rawValue, Key.glassIntensity) } }
    /// Line-by-line emphasis and glow on synced lyrics.
    var livingLyrics: Bool { didSet { save(livingLyrics, Key.livingLyrics) } }
    /// Pages and the player tint themselves from the artwork.
    var adaptiveBackgrounds: Bool { didSet { save(adaptiveBackgrounds, Key.adaptiveBackgrounds) } }
    /// Home and Library layouts draw in their own designed colours and scheme instead of the theme's.
    /// Off by default: every layout follows the theme unless the person opts in.
    var layoutColors: Bool { didSet { save(layoutColors, Key.layoutColors) } }
    /// The background behind every tab (AppearanceEngine).
    var background: AppBackground { didSet { save(background.rawValue, Key.background) } }
    /// Colours the person set for a background ("Customise on your own"), by the background's raw
    /// value. A background without an entry uses its own colours.
    var customBackgroundColors: [String: [UInt32]] { didSet { saveJSON(customBackgroundColors, Key.backgroundCustomColors) } }
    /// Brightness and intensity of the background's colour.
    var backgroundTuning: BackgroundTuning {
        didSet {
            save(backgroundTuning.brightness, Key.backgroundBrightness)
            save(backgroundTuning.intensity, Key.backgroundIntensity)
        }
    }
    /// The Experience Pack last applied, if the choices still match it (ExperiencePack.matches).
    var experience: ExperiencePack? { didSet { save(experience?.rawValue ?? "", Key.experience) } }
    /// How strongly the artwork's colours fill Now Playing (0.3…1). Lower is calmer and darker.
    var playerBackdropIntensity: Double { didSet { save(playerBackdropIntensity, Key.playerBackdropIntensity) } }
    static let playerBackdropRange: ClosedRange<Double> = 0.3...1
    /// How liquid the app's liquid looks are (0…1): the glowing blob cards and pages, the liquid
    /// backgrounds and the glass sheen. Low is calm and nearly still; high is wavy and glossy.
    var liquidity: Double { didSet { save(liquidity, Key.liquidity) } }
    static let liquidityRange: ClosedRange<Double> = 0...1
    static let liquidityDefault = 0.5

    // MARK: Phase 5

    /// Progress Bar Studio's style and options.
    var progress: ProgressOptions { didSet { saveJSON(progress, Key.progress) } }
    var controlStyle: ControlStyle { didSet { save(controlStyle.rawValue, Key.controlStyle) } }
    var controlDensity: ControlDensity { didSet { save(controlDensity.rawValue, Key.controlDensity) } }
    var artworkPresentation: ArtworkPresentation { didSet { save(artworkPresentation.rawValue, Key.artworkPresentation) } }
    var miniPlayerStyle: MiniPlayerStyle { didSet { save(miniPlayerStyle.rawValue, Key.miniPlayerStyle) } }
    /// Vinyl Studio's record turns while playing (it never turns paused, hidden, in Low Power Mode
    /// or under Reduce Motion, whatever this says).
    var vinylTurns: Bool { didSet { save(vinylTurns, Key.vinylTurns) } }
    /// VELORA Motion Objects: the small animated line illustrations in cards, headers, mixes, Radio and the insight.
    var motionObjects: Bool { didSet { save(motionObjects, Key.motionObjects) } }
    /// The themes made in Custom Theme Studio, and the one the studio slot uses.
    var customThemes: [CustomTheme] { didSet { saveJSON(customThemes, Key.customThemes) } }
    var customThemeID: UUID? { didSet { save(customThemeID?.uuidString ?? "", Key.customTheme) } }
    /// The saved Experience Packs, and the one last applied (while the choices still match it).
    var customPacks: [CustomPack] { didSet { saveJSON(customPacks, Key.customPacks) } }
    var customPackID: UUID? { didSet { save(customPackID?.uuidString ?? "", Key.customPack) } }
    /// Day and night themes.
    var schedule: ThemeSchedule { didSet { saveJSON(schedule, Key.schedule) } }
    /// Pure OLED Black while Low Power Mode is on.
    var lowPowerOLED: Bool { didSet { save(lowPowerOLED, Key.lowPowerOLED) } }
    /// Font Studio: the interface's face and size, and the song titles'.
    var fonts: FontOptions { didSet { saveJSON(fonts, Key.fonts) } }
    /// Lyrics Style Studio: the lyrics layout and everything it set.
    var lyrics: LyricsOptions { didSet { saveJSON(lyrics, Key.lyrics) } }
    /// Lock Screen Studio: the look of the system's Now Playing cover, apart from the player's.
    var lockScreen: LockScreenOptions { didSet { saveJSON(lockScreen, Key.lockScreen) } }
    /// Terminal Studio: how the terminal layouts are drawn.
    var terminal: TerminalOptions { didSet { saveJSON(terminal, Key.terminal) } }
    /// Immersive player: the controls hidden until the next tap. Not saved: it ends with the player.
    var immersivePlayer = false
    /// Moves when the schedule's period changes, so the theme re-resolves (see ThemeScheduleClock).
    var clock = Date()

    var customTheme: CustomTheme? {
        customThemes.first { $0.id == customThemeID } ?? customThemes.first
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        for key in Key.retired { defaults.removeObject(forKey: key) }
        func read<T: RawRepresentable>(_ key: String, _ fallback: T) -> T where T.RawValue == String {
            defaults.string(forKey: key).flatMap(T.init(rawValue:)) ?? fallback
        }
        func flag(_ key: String, _ fallback: Bool) -> Bool {
            // bool(forKey:) also reads "YES"/"NO" from the launch-argument domain, which `as? Bool` does not.
            defaults.object(forKey: key) == nil ? fallback : defaults.bool(forKey: key)
        }
        // A retired theme moves to its replacement, and is saved so.
        let storedTheme = defaults.string(forKey: Key.theme)
        let migratedTheme = ThemeID(stored: storedTheme)
        theme = migratedTheme
        if let storedTheme, storedTheme != migratedTheme.rawValue { defaults.set(migratedTheme.rawValue, forKey: Key.theme) }
        customAccent = defaults.string(forKey: Key.customAccent).flatMap(RGB.init(hexString:)) ?? AppearanceTheme.defaultAccent
        // Retired layouts move to their successor, and are saved so.
        func migrated<T: RawRepresentable>(_ key: String, _ make: (String?) -> T) -> T where T.RawValue == String {
            let raw = defaults.string(forKey: key)
            let value = make(raw)
            if let raw, raw != value.rawValue { defaults.set(value.rawValue, forKey: key) }
            return value
        }
        homeStyle = migrated(Key.homeStyle, HomeStyle.init(stored:))
        playerStyle = migrated(Key.playerStyle, PlayerStyle.init(stored:))
        libraryAppearance = .standard
        motionIntensity = read(Key.motionIntensity, MotionIntensity.balanced)
        glassIntensity = read(Key.glassIntensity, GlassIntensity.standard)
        livingLyrics = flag(Key.livingLyrics, true)
        adaptiveBackgrounds = flag(Key.adaptiveBackgrounds, true)
        layoutColors = flag(Key.layoutColors, false)
        // A retired background moves to its still counterpart (or Theme Default), and is saved so.
        let storedBackground = defaults.string(forKey: Key.background)
        let migratedBackground = AppBackground(stored: storedBackground)
        background = migratedBackground
        if let storedBackground, storedBackground != migratedBackground.rawValue {
            defaults.set(migratedBackground.rawValue, forKey: Key.background)
        }
        func number(_ key: String, _ fallback: Double, _ range: ClosedRange<Double>) -> Double {
            defaults.object(forKey: key) == nil ? fallback : min(max(defaults.double(forKey: key), range.lowerBound), range.upperBound)
        }
        backgroundTuning = BackgroundTuning(
            brightness: number(Key.backgroundBrightness, 1, BackgroundTuning.brightnessRange),
            intensity: number(Key.backgroundIntensity, 0.7, BackgroundTuning.intensityRange))
        experience = defaults.string(forKey: Key.experience).flatMap(ExperiencePack.init(rawValue:))
        playerBackdropIntensity = number(Key.playerBackdropIntensity, 0.85, Self.playerBackdropRange)
        liquidity = number(Key.liquidity, Self.liquidityDefault, Self.liquidityRange)
        // Phase 5: each read on its own, so one unreadable value never resets the others.
        func json<T: Decodable>(_ key: String, _ fallback: T) -> T {
            // A launch argument like '{"style":"wave"}' arrives parsed as a property-list dictionary.
            let parsed = defaults.dictionary(forKey: key).flatMap { try? JSONSerialization.data(withJSONObject: $0) }
            guard let data = defaults.data(forKey: key) ?? defaults.string(forKey: key)?.data(using: .utf8) ?? parsed else { return fallback }
            return (try? JSONDecoder().decode(T.self, from: data)) ?? fallback
        }
        progress = json(Key.progress, ProgressOptions()).sanitised()
        customBackgroundColors = json(Key.backgroundCustomColors, [String: [UInt32]]())
        controlStyle = read(Key.controlStyle, ControlStyle.default)
        controlDensity = read(Key.controlDensity, ControlDensity.automatic)
        artworkPresentation = read(Key.artworkPresentation, ArtworkPresentation.automatic)
        miniPlayerStyle = read(Key.miniPlayerStyle, MiniPlayerStyle.default)
        vinylTurns = flag(Key.vinylTurns, true)
        motionObjects = flag(Key.motionObjects, true)
        customThemes = json(Key.customThemes, [CustomTheme]()).map { $0.sanitised() }
        customThemeID = defaults.string(forKey: Key.customTheme).flatMap(UUID.init(uuidString:))
        customPacks = json(Key.customPacks, [CustomPack]()).map { $0.sanitised() }
        customPackID = defaults.string(forKey: Key.customPack).flatMap(UUID.init(uuidString:))
        schedule = json(Key.schedule, ThemeSchedule())
        lowPowerOLED = flag(Key.lowPowerOLED, false)
        fonts = json(Key.fonts, FontOptions()).sanitised()
        lyrics = json(Key.lyrics, LyricsOptions()).sanitised()
        homeStudio = json(Key.homeStudio, HomeStudioConfig()).sanitised()
        lockScreen = json(Key.lockScreen, LockScreenOptions()).sanitised()
        terminal = json(Key.terminal, TerminalOptions())
    }

    private func save(_ value: Any, _ key: String) { defaults.set(value, forKey: key) }

    private func saveJSON<T: Encodable>(_ value: T, _ key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }

    /// The theme in use right now: Low Power Mode's OLED override first, then the schedule, then
    /// the chosen theme.
    var activeTheme: ThemeID {
        if lowPowerOLED && PowerState.shared.lowPower { return .oled }
        if schedule.enabled { return ThemeID(stored: schedule.themeValue(at: clock)) }
        return theme
    }

    /// The theme the whole app draws in: the one source of truth for colours.
    var resolvedTheme: AppearanceTheme {
        AppearanceTheme.resolve(activeTheme, systemIsDark: false, customAccent: customAccent, studio: customTheme)
    }

    /// Back to the defaults, without touching any other setting.
    func reset() {
        theme = .system
        customAccent = AppearanceTheme.defaultAccent
        homeStyle = .default
        homeStudio = HomeStudioConfig()
        playerStyle = .default
        libraryAppearance = .standard
        motionIntensity = .balanced
        glassIntensity = .standard
        livingLyrics = true
        adaptiveBackgrounds = true
        layoutColors = false
        background = .themeCanvas
        backgroundTuning = BackgroundTuning()
        customBackgroundColors = [:]
        experience = nil
        playerBackdropIntensity = 0.85
        liquidity = Self.liquidityDefault
        resetPlayerLayouts()
        resetProgress()
        resetControls()
        miniPlayerStyle = .default
        schedule = ThemeSchedule()
        lowPowerOLED = false
        resetFonts()
        resetLyrics()
        resetLockScreen()
        terminal = TerminalOptions()
        // Saved custom themes and packs are the person's work: a reset never deletes them.
        customPackID = nil
    }

    // MARK: Reset by category

    func resetThemes() {
        theme = .system
        customAccent = AppearanceTheme.defaultAccent
        schedule = ThemeSchedule()
        lowPowerOLED = false
    }

    func resetBackgrounds() {
        background = .themeCanvas
        backgroundTuning = BackgroundTuning()
        customBackgroundColors = [:]
    }

    func resetPlayerLayouts() {
        playerStyle = .default
        playerBackdropIntensity = 0.85
        liquidity = Self.liquidityDefault
        vinylTurns = true
        motionObjects = true
    }

    func resetProgress() { progress = ProgressOptions() }

    func resetFonts() { fonts = FontOptions() }

    func resetLyrics() { lyrics = LyricsOptions() }

    func resetLockScreen() { lockScreen = LockScreenOptions() }

    func resetControls() {
        controlStyle = .default
        controlDensity = .automatic
        artworkPresentation = .automatic
    }
}

extension View {
    /// The appearance environment for a window or a presented sheet: the resolved theme, the
    /// glass and motion budgets, the accent tint and the colour scheme, all from one store.
    /// `fallback` is the scheme the Theme setting asks for; a pinned theme (Light, Frost, the dark
    /// themes) wins. `pinned: false` leaves the scheme alone (Now Playing draws its own).
    ///
    /// Applied straight onto the view rather than through a wrapper view: an extra container at
    /// the root left the first tabs a frame behind a Light/Dark switch (ThemeWiringTests).
    /// `window: true` (the app's window only) lets a global background show behind the pages.
    func appearanceRoot(_ appearance: AppearanceStore, fallback: ColorScheme?, pinned: Bool = true, window: Bool = false) -> some View {
        let theme = appearance.resolvedTheme
        return self
            .modifier(StudioText(studio: theme.studio))
            .environment(\.appearanceTheme, theme)
            .environment(\.progressOptions, appearance.progress)
            .environment(\.playerControlStyle, appearance.controlStyle)
            .environment(\.glassIntensity, appearance.glassIntensity)
            .environment(\.fontOptions, appearance.fonts)
            .environment(\.lyricsOptions, appearance.lyrics)
            .modifier(InterfaceFont(fonts: appearance.fonts))
            .environment(\.motionIntensity, appearance.motionIntensity)
            .environment(\.globalBackgroundActive, window && appearance.background.isGlobal)
            .tint(theme.accentColor)
            .environment(appearance)
            // Pure OLED Black is a dark-only background: it pins the window dark like a dark theme.
            .preferredColorScheme(pinned ? (window && appearance.background.forcesDark ? .dark : theme.colorScheme(fallback: fallback)) : nil)
    }
}

private struct SystemTypeSizeKey: EnvironmentKey {
    static let defaultValue: DynamicTypeSize? = nil
}

private extension EnvironmentValues {
    var systemTypeSize: DynamicTypeSize? {
        get { self[SystemTypeSizeKey.self] }
        set { self[SystemTypeSizeKey.self] = newValue }
    }
}

/// Font Studio's interface face and size: a design and a width for every system font that doesn't
/// name its own, and the text size moved against the system's Dynamic Type.
private struct InterfaceFont: ViewModifier {
    @Environment(\.dynamicTypeSize) private var current
    /// The size before an outer copy of this moved it: a sheet applies it again, and the step
    /// must not be taken twice.
    @Environment(\.systemTypeSize) private var outer
    let fonts: FontOptions
    func body(content: Content) -> some View {
        let system = outer ?? current
        content
            .environment(\.systemTypeSize, system)
            .fontDesign(fonts.ui.interfaceDesign)
            .fontWidth(fonts.ui.interfaceWidth)
            .dynamicTypeSize(fonts.typeSize(from: system))
    }
}

/// A custom theme's primary and secondary text colours, for every view that doesn't set its own.
private struct StudioText: ViewModifier {
    let studio: CustomTheme?
    func body(content: Content) -> some View {
        if let studio, let primary = RGB(hexString: studio.primaryText), let secondary = RGB(hexString: studio.secondaryText) {
            content.foregroundStyle(primary.color, secondary.color)
        } else {
            content
        }
    }
}

/// Keeps the scheduled theme current: wakes once at the next change of period, never on a tick.
struct ThemeScheduleClock: ViewModifier {
    let appearance: AppearanceStore
    func body(content: Content) -> some View {
        content.task(id: appearance.schedule) {
            guard appearance.schedule.enabled else { return }
            while !Task.isCancelled {
                appearance.clock = Date()
                let next = appearance.schedule.nextChange(after: Date())
                try? await Task.sleep(for: .seconds(max(next.timeIntervalSinceNow, 1) + 1))
            }
        }
    }
}

extension EnvironmentValues {
    /// The player's control style (Player Control Studio).
    @Entry var playerControlStyle: ControlStyle = .classic

    /// The motion budget after the system's Reduce Motion, which always wins.
    var effectiveMotion: MotionIntensity { accessibilityReduceMotion ? .off : motionIntensity }
}

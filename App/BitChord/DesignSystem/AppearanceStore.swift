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
        static let visualPreset = "appearance.visualPreset"
        static let renderQuality = "appearance.renderQuality"
        static let motionIntensity = "appearance.motionIntensity"
        static let glassIntensity = "appearance.glassIntensity"
        static let livingCover = "appearance.livingCover"
        static let livingLyrics = "appearance.livingLyrics"
        static let adaptiveBackgrounds = "appearance.adaptiveBackgrounds"
        static let layoutColors = "appearance.layoutColors"
        static let background = "appearance.background"
        static let backgroundSpeed = "appearance.backgroundSpeed"
        static let backgroundBrightness = "appearance.backgroundBrightness"
        static let backgroundIntensity = "appearance.backgroundIntensity"
        static let experience = "appearance.experience"
        static let playerBackdropIntensity = "appearance.playerBackdropIntensity"
    }

    @ObservationIgnored private let defaults: UserDefaults

    var theme: ThemeID { didSet { save(theme.rawValue, Key.theme) } }
    var customAccent: RGB { didSet { save(customAccent.hexString, Key.customAccent) } }
    var homeStyle: HomeStyle { didSet { save(homeStyle.rawValue, Key.homeStyle) } }
    var playerStyle: PlayerStyle { didSet { save(playerStyle.rawValue, Key.playerStyle) } }
    var libraryAppearance: LibraryAppearance { didSet { save(libraryAppearance.rawValue, Key.libraryAppearance) } }
    var visualPreset: VisualPreset { didSet { save(visualPreset.rawValue, Key.visualPreset) } }
    var renderQuality: RenderQuality { didSet { save(renderQuality.rawValue, Key.renderQuality) } }
    var motionIntensity: MotionIntensity { didSet { save(motionIntensity.rawValue, Key.motionIntensity) } }
    var glassIntensity: GlassIntensity { didSet { save(glassIntensity.rawValue, Key.glassIntensity) } }
    /// Slow Ken Burns drift on the Now Playing cover (generated motion, never a video).
    var livingCover: Bool { didSet { save(livingCover, Key.livingCover) } }
    /// Line-by-line emphasis and glow on synced lyrics.
    var livingLyrics: Bool { didSet { save(livingLyrics, Key.livingLyrics) } }
    /// Pages and the player tint themselves from the artwork.
    var adaptiveBackgrounds: Bool { didSet { save(adaptiveBackgrounds, Key.adaptiveBackgrounds) } }
    /// Home and Library layouts draw in their own designed colours and scheme instead of the theme's.
    /// Off by default: every layout follows the theme unless the person opts in.
    var layoutColors: Bool { didSet { save(layoutColors, Key.layoutColors) } }
    /// The background behind every tab (AppearanceEngine).
    var background: AppBackground { didSet { save(background.rawValue, Key.background) } }
    /// Speed, brightness and intensity of the moving backgrounds.
    var backgroundTuning: BackgroundTuning {
        didSet {
            save(backgroundTuning.speed, Key.backgroundSpeed)
            save(backgroundTuning.brightness, Key.backgroundBrightness)
            save(backgroundTuning.intensity, Key.backgroundIntensity)
        }
    }
    /// The Experience Pack last applied, if the choices still match it (ExperiencePack.matches).
    var experience: ExperiencePack? { didSet { save(experience?.rawValue ?? "", Key.experience) } }
    /// How strongly the artwork's colours fill Now Playing (0.3…1). Lower is calmer and darker.
    var playerBackdropIntensity: Double { didSet { save(playerBackdropIntensity, Key.playerBackdropIntensity) } }
    static let playerBackdropRange: ClosedRange<Double> = 0.3...1

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        func read<T: RawRepresentable>(_ key: String, _ fallback: T) -> T where T.RawValue == String {
            defaults.string(forKey: key).flatMap(T.init(rawValue:)) ?? fallback
        }
        func flag(_ key: String, _ fallback: Bool) -> Bool {
            // bool(forKey:) also reads "YES"/"NO" from the launch-argument domain, which `as? Bool` does not.
            defaults.object(forKey: key) == nil ? fallback : defaults.bool(forKey: key)
        }
        theme = read(Key.theme, ThemeID.system)
        customAccent = defaults.string(forKey: Key.customAccent).flatMap(RGB.init(hexString:)) ?? AppearanceTheme.defaultAccent
        homeStyle = read(Key.homeStyle, HomeStyle.default)
        playerStyle = read(Key.playerStyle, PlayerStyle.default)
        libraryAppearance = read(Key.libraryAppearance, LibraryAppearance.standard)
        visualPreset = read(Key.visualPreset, VisualPreset.livingAurora)
        renderQuality = read(Key.renderQuality, RenderQuality.balanced)
        motionIntensity = read(Key.motionIntensity, MotionIntensity.balanced)
        glassIntensity = read(Key.glassIntensity, GlassIntensity.standard)
        livingCover = flag(Key.livingCover, true)
        livingLyrics = flag(Key.livingLyrics, true)
        adaptiveBackgrounds = flag(Key.adaptiveBackgrounds, true)
        layoutColors = flag(Key.layoutColors, false)
        background = read(Key.background, AppBackground.themeCanvas)
        func number(_ key: String, _ fallback: Double, _ range: ClosedRange<Double>) -> Double {
            defaults.object(forKey: key) == nil ? fallback : min(max(defaults.double(forKey: key), range.lowerBound), range.upperBound)
        }
        backgroundTuning = BackgroundTuning(
            speed: number(Key.backgroundSpeed, 1, BackgroundTuning.speedRange),
            brightness: number(Key.backgroundBrightness, 1, BackgroundTuning.brightnessRange),
            intensity: number(Key.backgroundIntensity, 0.7, BackgroundTuning.intensityRange))
        experience = defaults.string(forKey: Key.experience).flatMap(ExperiencePack.init(rawValue:))
        playerBackdropIntensity = number(Key.playerBackdropIntensity, 0.85, Self.playerBackdropRange)
    }

    private func save(_ value: Any, _ key: String) { defaults.set(value, forKey: key) }

    /// The theme the whole app draws in: the one source of truth for colours.
    var resolvedTheme: AppearanceTheme {
        AppearanceTheme.resolve(theme, systemIsDark: false, customAccent: customAccent)
    }

    /// Back to the defaults, without touching any other setting.
    func reset() {
        theme = .system
        customAccent = AppearanceTheme.defaultAccent
        homeStyle = .default
        playerStyle = .default
        libraryAppearance = .standard
        visualPreset = .livingAurora
        renderQuality = .balanced
        motionIntensity = .balanced
        glassIntensity = .standard
        livingCover = true
        livingLyrics = true
        adaptiveBackgrounds = true
        layoutColors = false
        background = .themeCanvas
        backgroundTuning = BackgroundTuning()
        experience = nil
        playerBackdropIntensity = 0.85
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
            .environment(\.appearanceTheme, theme)
            .environment(\.glassIntensity, appearance.glassIntensity)
            .environment(\.motionIntensity, appearance.motionIntensity)
            .environment(\.globalBackgroundActive, window && appearance.background.isGlobal)
            .tint(theme.accentColor)
            .environment(appearance)
            // Pure OLED Black is a dark-only background: it pins the window dark like a dark theme.
            .preferredColorScheme(pinned ? (window && appearance.background.forcesDark ? .dark : theme.colorScheme(fallback: fallback)) : nil)
    }
}

extension EnvironmentValues {
    /// The motion budget after the system's Reduce Motion, which always wins.
    var effectiveMotion: MotionIntensity { accessibilityReduceMotion ? .off : motionIntensity }
}

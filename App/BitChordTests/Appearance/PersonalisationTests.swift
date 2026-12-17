@testable import BitChord
import SwiftUI
import XCTest

/// Phase 5: custom themes, packs, the schedule, progress options and artwork presentation.
final class PersonalisationTests: XCTestCase {
    private var suites: [String] = []

    private func freshDefaults() -> UserDefaults {
        let name = "PersonalisationTests-\(UUID().uuidString)"
        suites.append(name)
        return UserDefaults(suiteName: name)!
    }

    override func tearDown() {
        // Leave no test suites behind on the simulator.
        for name in suites { UserDefaults().removePersistentDomain(forName: name) }
        suites = []
        super.tearDown()
    }

    func testTemplatesAreValidAndReadable() {
        XCTAssertEqual(CustomTheme.templates.map(\.name), ["Midnight Aurora", "Rose Silk", "Ocean Depth", "Champagne",
                                                           "Obsidian", "Emerald Mist", "Cherry Noir", "Arctic Frost"])
        for template in CustomTheme.templates {
            XCTAssertEqual(template.sanitised(), template, template.name)
            XCTAssertTrue(CustomTheme.stopRange.contains(template.stops.count), template.name)
            let text = RGB(hexString: template.primaryText)!
            XCTAssertGreaterThanOrEqual(Contrast.ratio(text, template.canvas), 4.5, template.name)
            // The scheme follows the canvas: light text on dark canvases.
            XCTAssertEqual(template.isDark, Contrast.relativeLuminance(text) > 0.5, template.name)
        }
    }

    func testSanitisingClampsAnImportedTheme() {
        var theme = CustomTheme.templates[0]
        theme.name = "   "
        theme.stops = [ThemeStop(hex: "nonsense", location: 3)]
        theme.cornerRadius = 400
        theme.glassOpacity = -1
        theme.accent = "#GGG"
        let clean = theme.sanitised()
        XCTAssertEqual(clean.name, "My Theme")
        XCTAssertEqual(clean.stops.count, 2)
        XCTAssertEqual(clean.cornerRadius, CustomTheme.cornerRange.upperBound)
        XCTAssertEqual(clean.glassOpacity, 0)
        XCTAssertNotNil(RGB(hexString: clean.accent))
    }

    func testAStudioThemeResolvesThroughTheOneResolver() {
        let theme = CustomTheme.templates[1] // Rose Silk, light
        let resolved = AppearanceTheme.resolve(.studio, systemIsDark: true, studio: theme)
        XCTAssertEqual(resolved.id, .studio)
        XCTAssertEqual(resolved.scheme, .light)
        XCTAssertEqual(resolved.accent.hexString, theme.accent)
        XCTAssertEqual(resolved.studio, theme)
        let tokens = AppearanceTokens(theme: resolved, glass: .standard)
        XCTAssertEqual(tokens.corner, theme.cornerRadius)
        XCTAssertEqual(tokens.cornerOverride, theme.cornerRadius)
        // No theme saved yet: the slot draws Dark, never nothing.
        XCTAssertTrue(AppearanceTheme.resolve(.studio, systemIsDark: false).isDark)
    }

    func testExportAndImportRoundTripWithFreshIdentities() throws {
        let theme = CustomTheme.templates[2]
        var pack = CustomPack(name: "Night", theme: "studio", customTheme: theme.id, background: "pureBlack", home: "monthlyPulse",
                              library: "index", player: "orbitGlass", progress: ProgressOptions(), controls: "glass",
                              density: "compact", miniPlayer: "capsule", artwork: "automatic", glass: "reduced")
        pack.progress.style = .wave
        let data = AppearanceArchive.encode(themes: [theme], packs: [pack])
        let archive = try AppearanceArchive.decode(data)
        XCTAssertEqual(archive.themes.count, 1)
        XCTAssertNotEqual(archive.themes[0].id, theme.id)
        XCTAssertEqual(archive.themes[0].name, theme.name)
        XCTAssertEqual(archive.packs[0].progress.style, .wave)
        // The pack follows its theme to the theme's new identity.
        XCTAssertEqual(archive.packs[0].customTheme, archive.themes[0].id)
        XCTAssertThrowsError(try AppearanceArchive.decode(Data("{}".utf8)))
        XCTAssertThrowsError(try AppearanceArchive.decode(Data(#"{"kind":"other","version":1,"themes":[],"packs":[]}"#.utf8)))
        XCTAssertThrowsError(try AppearanceArchive.decode(Data(#"{"kind":"velora.appearance","version":99,"themes":[],"packs":[]}"#.utf8)))
    }

    @MainActor
    func testEveryChoicePersistsOnItsOwn() {
        let defaults = freshDefaults()
        let store = AppearanceStore(defaults: defaults)
        store.progress.style = .segmented
        store.progress.thickness = 9
        store.controlStyle = .softTouch
        store.controlDensity = .spacious
        store.artworkPresentation = .circular
        store.miniPlayerStyle = .artworkTinted
        store.vinylTurns = false
        store.customThemes = [CustomTheme.templates[4]]
        store.customThemeID = CustomTheme.templates[4].id
        store.theme = .studio
        store.schedule.enabled = true
        store.lowPowerOLED = true
        let reread = AppearanceStore(defaults: defaults)
        XCTAssertEqual(reread.progress.style, .segmented)
        XCTAssertEqual(reread.progress.thickness, 9)
        XCTAssertEqual(reread.controlStyle, .softTouch)
        XCTAssertEqual(reread.controlDensity, .spacious)
        XCTAssertEqual(reread.artworkPresentation, .circular)
        XCTAssertEqual(reread.miniPlayerStyle, .artworkTinted)
        XCTAssertFalse(reread.vinylTurns)
        XCTAssertEqual(reread.customTheme?.name, "Obsidian")
        XCTAssertEqual(reread.theme, .studio)
        XCTAssertTrue(reread.schedule.enabled)
        XCTAssertTrue(reread.lowPowerOLED)
    }

    /// A store from before Phase 5 opens with the defaults, its old choices untouched; an unreadable
    /// value resets only itself.
    @MainActor
    func testOlderStoresMigrateSafely() {
        let defaults = freshDefaults()
        defaults.set("vinyl", forKey: AppearanceStore.Key.playerStyle)
        defaults.set("midnightInk", forKey: AppearanceStore.Key.theme)
        defaults.set(Data("not json".utf8), forKey: AppearanceStore.Key.customThemes)
        defaults.set(#"{"style":"wave"}"#, forKey: AppearanceStore.Key.progress)
        let store = AppearanceStore(defaults: defaults)
        XCTAssertEqual(store.playerStyle, .vinyl)
        XCTAssertEqual(store.theme, .midnightInk)
        XCTAssertEqual(store.customThemes, [])
        XCTAssertEqual(store.progress.style, .wave)
        XCTAssertEqual(store.progress.thickness, ProgressOptions().thickness)
        XCTAssertEqual(store.controlStyle, .classic)
        XCTAssertEqual(store.miniPlayerStyle, .liquidGlass)
        XCTAssertTrue(store.vinylTurns)
        // Thin Line is the default: the player looks as it did unless the person changes it.
        XCTAssertEqual(ProgressStyle.default, .thinLine)
    }

    @MainActor
    func testPacksCaptureApplyAndMatch() {
        let store = AppearanceStore(defaults: freshDefaults())
        store.playerStyle = .orbitGlass
        store.progress.style = .dots
        store.miniPlayerStyle = .capsule
        let pack = CustomPack.capture(store, name: "Orbit")
        XCTAssertTrue(pack.matches(store))
        store.reset()
        XCTAssertFalse(pack.matches(store))
        pack.apply(to: store)
        XCTAssertEqual(store.playerStyle, .orbitGlass)
        XCTAssertEqual(store.progress.style, .dots)
        XCTAssertEqual(store.miniPlayerStyle, .capsule)
        XCTAssertEqual(store.customPackID, pack.id)
        XCTAssertTrue(pack.matches(store))
        XCTAssertNotEqual(pack.duplicated().id, pack.id)
    }

    @MainActor
    func testResetKeepsSavedThemesAndPacks() {
        let store = AppearanceStore(defaults: freshDefaults())
        store.customThemes = [CustomTheme.templates[0]]
        store.customPacks = [CustomPack.capture(store, name: "Keep")]
        store.progress.style = .circular
        store.resetProgress()
        XCTAssertEqual(store.progress, ProgressOptions())
        store.reset()
        XCTAssertEqual(store.customThemes.count, 1)
        XCTAssertEqual(store.customPacks.count, 1)
    }

    @MainActor
    func testScheduleAndLowPowerPickTheActiveTheme() {
        var schedule = ThemeSchedule()
        schedule.enabled = true
        XCTAssertTrue(schedule.isDay(at: 12 * 60))
        XCTAssertFalse(schedule.isDay(at: 23 * 60))
        XCTAssertFalse(schedule.isDay(at: 3 * 60))
        // Across midnight.
        schedule.dayStarts = 22 * 60
        schedule.nightStarts = 6 * 60
        XCTAssertTrue(schedule.isDay(at: 23 * 60))
        XCTAssertFalse(schedule.isDay(at: 12 * 60))
        let now = Date()
        XCTAssertGreaterThan(schedule.nextChange(after: now), now)

        let store = AppearanceStore(defaults: freshDefaults())
        store.theme = .porcelain
        XCTAssertEqual(store.activeTheme, .porcelain)
        var night = ThemeSchedule()
        night.enabled = true
        night.dayStarts = 0
        night.nightStarts = 0 // equal: always day
        night.dayTheme = ThemeID.carbon.rawValue
        store.schedule = night
        XCTAssertEqual(store.activeTheme, .carbon)
        XCTAssertEqual(store.theme, .porcelain, "the schedule never overwrites the chosen theme")
    }

    func testArtworkPresentationRespectsTheLayout() {
        XCTAssertNil(ArtworkPresentation.automatic.incompatibility(with: .vinyl))
        XCTAssertNotNil(ArtworkPresentation.square.incompatibility(with: .vinyl))
        XCTAssertNotNil(ArtworkPresentation.rounded.incompatibility(with: .orbitGlass))
        XCTAssertNotNil(ArtworkPresentation.fullBleed.incompatibility(with: .typographyFirst))
        XCTAssertNil(ArtworkPresentation.circular.incompatibility(with: .classic))
        XCTAssertEqual(PlayerStyle.classic.sleeveCorner(side: 300, presentation: .circular), 150)
        // An incompatible choice leaves the layout's own shape.
        XCTAssertEqual(PlayerStyle.vinyl.sleeveCorner(side: 300, presentation: .square), PlayerStyle.vinyl.sleeveCorner(side: 300))
        XCTAssertTrue(PlayerStyle.classic.fullBleed(presentation: .fullBleed, cinematicSetting: false))
        XCTAssertFalse(PlayerStyle.cinematic.fullBleed(presentation: .square, cinematicSetting: true))
        XCTAssertTrue(PlayerStyle.cinematic.fullBleed(presentation: .automatic, cinematicSetting: true))
        XCTAssertTrue(PlayerStyle.portraitCinema.fullBleed(presentation: .automatic, cinematicSetting: false))
    }

    func testDecorativeProgressStylesSaySo() {
        XCTAssertEqual(ProgressStyle.allCases.filter(\.isDecorativeShape), [.wave, .spectrum])
        for style in [ProgressStyle.wave, .spectrum] {
            XCTAssertTrue(style.summary.contains("not"), "\(style) must say it is not the audio")
        }
        var options = ProgressOptions()
        options.thickness = 100
        options.accentHex = "zzz"
        XCTAssertEqual(options.sanitised().thickness, ProgressOptions.thicknessRange.upperBound)
        XCTAssertNil(options.sanitised().accentHex)
    }

    func testWCAGContrast() {
        XCTAssertEqual(Contrast.ratio(RGB(hex: 0xFFFFFF), RGB(hex: 0x000000)), 21, accuracy: 0.01)
        XCTAssertEqual(Contrast.ratio(RGB(hex: 0x777777), RGB(hex: 0x777777)), 1, accuracy: 0.001)
    }
}

extension XCTestCase {
    /// A throwaway defaults suite, removed when the test ends, so runs leave no plists behind.
    func scratchDefaults() -> UserDefaults {
        let name = "AppearanceTests-\(UUID().uuidString)"
        addTeardownBlock { UserDefaults().removePersistentDomain(forName: name) }
        return UserDefaults(suiteName: name)!
    }
}

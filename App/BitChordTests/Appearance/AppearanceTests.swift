@testable import BitChord
import SwiftUI
import XCTest

final class AppearanceThemeTests: XCTestCase {
    func testEveryThemeResolvesAndCounts() {
        // Phase 3: the originals preserved, the seven approved experiences added (Crimson Eclipse withdrawn).
        XCTAssertEqual(ThemeID.allCases.count, 21)
        XCTAssertEqual(HomeStyle.allCases.count, 15)
        XCTAssertEqual(PlayerStyle.allCases.count, 19)
        XCTAssertEqual(VisualPreset.allCases.count, 18)
        XCTAssertEqual(LibraryAppearance.allCases.count, 6)
        XCTAssertEqual(AppBackground.allCases.count, 10)
        XCTAssertEqual(ExperiencePack.allCases.count, 7)
        for id in ThemeID.allCases {
            XCTAssertEqual(AppearanceTheme.resolve(id, systemIsDark: true).id, id)
        }
    }

    func testSystemFollowsTheThemeSettingAndPinnedThemesWin() {
        let system = AppearanceTheme.resolve(.system, systemIsDark: false)
        XCTAssertFalse(system.isDark)
        XCTAssertNil(system.colorScheme(fallback: nil))
        XCTAssertEqual(system.colorScheme(fallback: .dark), .dark)
        XCTAssertEqual(AppearanceTheme.resolve(.frost, systemIsDark: true).colorScheme(fallback: .dark), .light)
        XCTAssertEqual(AppearanceTheme.resolve(.midnight, systemIsDark: false).colorScheme(fallback: .light), .dark)
    }

    func testCustomAccentAndHexRoundTrip() {
        let accent = RGB(hexString: "#12AB9C")!
        XCTAssertEqual(accent.hexString, "#12AB9C")
        XCTAssertEqual(AppearanceTheme.resolve(.custom, systemIsDark: true, customAccent: accent).accent, accent)
        XCTAssertNil(RGB(hexString: "zz"))
    }

    @MainActor
    func testStorePersistsAndResets() {
        let defaults = UserDefaults(suiteName: "AppearanceTests-\(UUID().uuidString)")!
        let store = AppearanceStore(defaults: defaults)
        store.theme = .ocean
        store.playerStyle = .vinyl
        store.homeStyle = .mosaicFlow
        store.livingCover = false
        let reloaded = AppearanceStore(defaults: defaults)
        XCTAssertEqual(reloaded.theme, .ocean)
        XCTAssertEqual(reloaded.playerStyle, .vinyl)
        XCTAssertEqual(reloaded.homeStyle, .mosaicFlow)
        XCTAssertFalse(reloaded.livingCover)
        reloaded.reset()
        XCTAssertEqual(AppearanceStore(defaults: defaults).theme, .system)
    }

    /// Every layout follows the theme unless the person turns on Layout colours (Phase 3.0): no
    /// layout pins a scheme by default; with the setting on, the designed-dark ones pin dark,
    /// Editorial Bento light, and the theme-following ones (Signature, Native, Standard) still nothing.
    @MainActor
    func testLayoutsFollowTheThemeUnlessLayoutColoursIsOn() {
        let store = AppearanceStore.shared
        let saved = store.layoutColors
        defer { store.layoutColors = saved }
        store.layoutColors = false
        for style in HomeStyle.allCases {
            XCTAssertNil(style.scheme, "\(style)")
            XCTAssertTrue(style.followsTheme, "\(style)")
        }
        for layout in LibraryAppearance.allCases { XCTAssertNil(layout.scheme, "\(layout)") }
        store.layoutColors = true
        XCTAssertEqual(HomeStyle.cinematic.scheme, .dark)
        XCTAssertEqual(HomeStyle.editorialBento.scheme, .light)
        XCTAssertNil(HomeStyle.signature.scheme)
        XCTAssertNil(HomeStyle.nativeElegance.scheme)
        XCTAssertEqual(LibraryAppearance.auroraGlass.scheme, .dark)
        XCTAssertNil(LibraryAppearance.standard.scheme)
    }

    /// Flags read "YES"/"NO" strings (the launch-argument domain) as well as stored Booleans.
    @MainActor
    func testFlagsReadStringBooleans() {
        let defaults = UserDefaults(suiteName: "AppearanceTests-\(UUID().uuidString)")!
        defaults.set("YES", forKey: AppearanceStore.Key.layoutColors)
        defaults.set("NO", forKey: AppearanceStore.Key.livingCover)
        let store = AppearanceStore(defaults: defaults)
        XCTAssertTrue(store.layoutColors)
        XCTAssertFalse(store.livingCover)
        XCTAssertTrue(AppearanceStore(defaults: UserDefaults(suiteName: "AppearanceTests-\(UUID().uuidString)")!).livingLyrics)
    }

    /// The global background persists and resets; only the moving ones replace the pages' canvas.
    @MainActor
    func testGlobalBackgroundPersistsAndOnlyMovingOnesAreGlobal() {
        let defaults = UserDefaults(suiteName: "AppearanceTests-\(UUID().uuidString)")!
        let store = AppearanceStore(defaults: defaults)
        XCTAssertEqual(store.background, .themeCanvas)
        XCTAssertFalse(AppBackground.themeCanvas.isGlobal)
        store.background = .livingAurora
        XCTAssertEqual(AppearanceStore(defaults: defaults).background, .livingAurora)
        XCTAssertTrue(AppBackground.livingAurora.isGlobal)
        store.reset()
        XCTAssertEqual(AppearanceStore(defaults: defaults).background, .themeCanvas)
    }

    /// Tokens follow the glass setting: richer glass, a more translucent card and stronger tint.
    func testTokensFollowTheGlassSetting() {
        let theme = AppearanceTheme.resolve(.midnight, systemIsDark: true)
        XCTAssertEqual(AppearanceTokens(theme: theme, glass: .reduced).glassTint, 0)
        XCTAssertLessThan(AppearanceTokens(theme: theme, glass: .standard).glassTint,
                          AppearanceTokens(theme: theme, glass: .rich).glassTint)
        XCTAssertEqual(AppearanceTokens(theme: theme, glass: .standard).corner, Space.cardCorner)
    }

    /// No two themes share a palette, and no two layouts or presets share a name or a line.
    func testNothingIsASuperficialDuplicate() {
        let palettes = ThemeID.allCases.filter { ![.system, .adaptive, .custom].contains($0) }
            .map { AppearanceTheme.resolve($0, systemIsDark: true) }
            .map { "\($0.canvas.hexString)\($0.accent.hexString)" }
        XCTAssertEqual(Set(palettes).count, palettes.count)
        XCTAssertEqual(Set(HomeStyle.allCases.map(\.summary)).count, HomeStyle.allCases.count)
        XCTAssertEqual(Set(PlayerStyle.allCases.map(\.summary)).count, PlayerStyle.allCases.count)
        XCTAssertEqual(Set(VisualPreset.allCases.map(\.summary)).count, VisualPreset.allCases.count)
        XCTAssertEqual(Set(LibraryAppearance.allCases.map(\.summary)).count, LibraryAppearance.allCases.count)
        XCTAssertEqual(Set(AppBackground.allCases.map(\.summary)).count, AppBackground.allCases.count)
        XCTAssertEqual(Set(HomeStyle.allCases.map(\.title)).count, HomeStyle.allCases.count)
        XCTAssertEqual(Set(ExperiencePack.allCases.map(\.background)).count, ExperiencePack.allCases.count)
    }

    /// The originals stay where they were, with their defaults.
    func testOriginalsArePreserved() {
        XCTAssertEqual(HomeStyle.default, .signature)
        XCTAssertEqual(PlayerStyle.default, .cinematic)
        XCTAssertEqual(Array(ThemeID.allCases.prefix(14)), [.system, .light, .dark, .oled, .adaptive, .midnight, .amethyst, .crimson, .ocean, .emerald, .frost, .sunset, .obsidian, .custom])
        XCTAssertEqual(Array(PlayerStyle.allCases.prefix(12)).last, .mosaicFlow)
        XCTAssertEqual(Array(LibraryAppearance.allCases.prefix(3)), [.standard, .auroraGlass, .mosaicFlow])
    }

    /// Ten backgrounds: Static and Pure OLED Black hold still; Pure OLED Black pins the window dark.
    func testBackgroundsMoveOnlyWhereTheySayTheyDo() {
        XCTAssertFalse(AppBackground.themeCanvas.moves)
        XCTAssertFalse(AppBackground.pureBlack.moves)
        XCTAssertTrue(AppBackground.pureBlack.isGlobal)
        XCTAssertTrue(AppBackground.pureBlack.forcesDark)
        for background in AppBackground.allCases where background != .themeCanvas && background != .pureBlack {
            XCTAssertTrue(background.moves, "\(background)")
            XCTAssertFalse(background.forcesDark)
        }
    }

    /// Speed, brightness and intensity persist, clamp on read and reset.
    @MainActor
    func testBackgroundTuningPersistsClampsAndResets() {
        let defaults = UserDefaults(suiteName: "AppearanceTests-\(UUID().uuidString)")!
        let store = AppearanceStore(defaults: defaults)
        XCTAssertEqual(store.backgroundTuning, BackgroundTuning())
        store.backgroundTuning = BackgroundTuning(speed: 1.5, brightness: 0.8, intensity: 0.3)
        XCTAssertEqual(AppearanceStore(defaults: defaults).backgroundTuning, BackgroundTuning(speed: 1.5, brightness: 0.8, intensity: 0.3))
        defaults.set(9.0, forKey: AppearanceStore.Key.backgroundSpeed)
        XCTAssertEqual(AppearanceStore(defaults: defaults).backgroundTuning.speed, BackgroundTuning.speedRange.upperBound)
        store.reset()
        XCTAssertEqual(AppearanceStore(defaults: defaults).backgroundTuning, BackgroundTuning())
    }

    /// A pack sets every part; changing one part afterwards keeps the rest and the pack no longer matches.
    @MainActor
    func testExperiencePacksApplyPersistAndStayIndependent() {
        let defaults = UserDefaults(suiteName: "AppearanceTests-\(UUID().uuidString)")!
        let store = AppearanceStore(defaults: defaults)
        for pack in ExperiencePack.allCases {
            pack.apply(to: store)
            XCTAssertTrue(pack.matches(store), "\(pack)")
            let reread = AppearanceStore(defaults: defaults)
            XCTAssertTrue(pack.matches(reread), "\(pack) persisted")
            XCTAssertEqual(reread.experience, pack)
            XCTAssertEqual(ExperiencePack.allCases.filter { $0.matches(store) }, [pack])
        }
        ExperiencePack.livingCinema.apply(to: store)
        store.libraryAppearance = .index
        XCTAssertFalse(ExperiencePack.livingCinema.matches(store))
        XCTAssertEqual(store.homeStyle, .livingCinema)
        XCTAssertEqual(store.playerStyle, .livingCinema)
        XCTAssertEqual(store.background, .artworkFusion)
    }

    /// The experience layouts follow the theme by default; Spatial Glass is designed light.
    @MainActor
    func testExperienceLayoutsFollowTheTheme() {
        for style in HomeStyle.allCases where style.isExperience {
            XCTAssertTrue(style.hasGeneratedMotion)
        }
        XCTAssertEqual(HomeStyle.spatialGlass.designScheme, .light)
        XCTAssertEqual(HomeStyle.nebulaGlass.designScheme, .dark)
        XCTAssertTrue(PlayerStyle.livingCinema.forcesFullBleed)
        XCTAssertTrue(PlayerStyle.livingCinema.deckOnGlass)
        XCTAssertTrue(PlayerStyle.livingCinema.showsCinemaLyrics)
        XCTAssertTrue(PlayerStyle.pureLiquid.hasGeneratedMotion)
        XCTAssertFalse(PlayerStyle.classic.hasGeneratedMotion)
    }

    /// Moving backgrounds hold still under Reduce Motion / Motion off, Low Power Mode, an inactive
    /// scene and a hidden tab; Static and Pure OLED Black never move.
    func testBackgroundMotionGate() {
        XCTAssertTrue(BackgroundCanvas.animates(.liquidLava, running: true, motion: .balanced, active: true, lowPower: false))
        XCTAssertFalse(BackgroundCanvas.animates(.liquidLava, running: true, motion: .off, active: true, lowPower: false))
        XCTAssertFalse(BackgroundCanvas.animates(.liquidLava, running: true, motion: .balanced, active: true, lowPower: true))
        XCTAssertFalse(BackgroundCanvas.animates(.liquidLava, running: true, motion: .balanced, active: false, lowPower: false))
        XCTAssertFalse(BackgroundCanvas.animates(.liquidLava, running: false, motion: .balanced, active: true, lowPower: false))
        XCTAssertFalse(BackgroundCanvas.animates(.themeCanvas, running: true, motion: .vivid, active: true, lowPower: false))
        XCTAssertFalse(BackgroundCanvas.animates(.pureBlack, running: true, motion: .vivid, active: true, lowPower: false))
        XCTAssertEqual(RenderQuality.effective(.high, lowPower: true), .batterySaver)
    }

    /// Player Appearance's backdrop intensity persists, is clamped on read and resets.
    @MainActor
    func testPlayerBackdropIntensityPersistsClampsAndResets() {
        let defaults = UserDefaults(suiteName: "AppearanceTests-\(UUID().uuidString)")!
        let store = AppearanceStore(defaults: defaults)
        XCTAssertEqual(store.playerBackdropIntensity, 0.85)
        store.playerBackdropIntensity = 0.5
        XCTAssertEqual(AppearanceStore(defaults: defaults).playerBackdropIntensity, 0.5)
        defaults.set(0.0, forKey: AppearanceStore.Key.playerBackdropIntensity)
        XCTAssertEqual(AppearanceStore(defaults: defaults).playerBackdropIntensity, AppearanceStore.playerBackdropRange.lowerBound)
        store.reset()
        XCTAssertEqual(AppearanceStore(defaults: defaults).playerBackdropIntensity, 0.85)
    }

    /// A layout's composition anchor keeps the cover inside its slot, and full-size covers never move.
    func testSleeveShiftStaysInsideTheSlot() {
        for style in PlayerStyle.allCases {
            let side: CGFloat = 300
            let shift = style.sleeveShift(side: side)
            let room = side * (1 - style.sleeveScale) / 2
            XCTAssertLessThanOrEqual(abs(shift.width), room + 0.001, "\(style)")
            XCTAssertLessThanOrEqual(abs(shift.height), room + 0.001, "\(style)")
            if style.sleeveScale == 1 { XCTAssertEqual(shift, .zero, "\(style)") }
        }
        XCTAssertNotEqual(PlayerStyle.liquidChrome.sleeveShift(side: 300), .zero)
    }
}

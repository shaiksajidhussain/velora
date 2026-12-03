@testable import BitChord
import SwiftUI
import XCTest

final class AppearanceThemeTests: XCTestCase {
    func testEveryThemeResolvesAndCounts() {
        XCTAssertEqual(ThemeID.allCases.count, 14)
        XCTAssertEqual(HomeStyle.allCases.count, 8)
        XCTAssertEqual(PlayerStyle.allCases.count, 12)
        XCTAssertEqual(VisualPreset.allCases.count, 11)
        XCTAssertEqual(LibraryAppearance.allCases.count, 3)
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
}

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
}

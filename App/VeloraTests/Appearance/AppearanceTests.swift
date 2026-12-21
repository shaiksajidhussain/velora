@testable import Velora
import SwiftUI
import XCTest

final class AppearanceThemeTests: XCTestCase {
    func testEveryThemeResolvesAndCounts() {
        // 36 designed themes plus the studio slot, 49 Home and 16 player layouts.
        XCTAssertEqual(ThemeID.builtIn.count, 36)
        XCTAssertEqual(ThemeID.allCases.count, 37)
        XCTAssertEqual(HomeStyle.allCases.count, 20)
        XCTAssertEqual(PlayerStyle.allCases.count, 16)
        XCTAssertEqual(ProgressStyle.allCases.count, 9)
        XCTAssertEqual(ControlStyle.allCases.count, 6)
        XCTAssertEqual(MiniPlayerStyle.allCases.count, 10)
        XCTAssertEqual(CustomTheme.templates.count, 8)
        XCTAssertEqual(LibraryAppearance.allCases.count, 11)
        XCTAssertEqual(AppBackground.allCases.count, 41)
        XCTAssertEqual(ExperiencePack.allCases.count, 18)
        for id in ThemeID.allCases {
            XCTAssertEqual(AppearanceTheme.resolve(id, systemIsDark: true).id, id)
        }
    }

    func testSystemFollowsTheThemeSettingAndPinnedThemesWin() {
        let system = AppearanceTheme.resolve(.system, systemIsDark: false)
        XCTAssertFalse(system.isDark)
        XCTAssertNil(system.colorScheme(fallback: nil))
        XCTAssertEqual(system.colorScheme(fallback: .dark), .dark)
        XCTAssertEqual(AppearanceTheme.resolve(.nordic, systemIsDark: true).colorScheme(fallback: .dark), .light)
        XCTAssertEqual(AppearanceTheme.resolve(.midnightInk, systemIsDark: false).colorScheme(fallback: .light), .dark)
    }

    func testCustomAccentAndHexRoundTrip() {
        let accent = RGB(hexString: "#12AB9C")!
        XCTAssertEqual(accent.hexString, "#12AB9C")
        XCTAssertEqual(AppearanceTheme.resolve(.custom, systemIsDark: true, customAccent: accent).accent, accent)
        XCTAssertNil(RGB(hexString: "zz"))
    }

    /// Random changes every part on every press, never to a theme that follows something else.
    @MainActor
    func testRandomLookChangesEveryPartEachTime() {
        let store = AppearanceStore(defaults: scratchDefaults())
        ExperiencePack.essential.apply(to: store)
        for _ in 0..<40 {
            let before = (store.theme, store.background, store.homeStyle, store.playerStyle, store.libraryAppearance)
            RandomLook.apply(to: store)
            XCTAssertNotEqual(store.theme, before.0)
            XCTAssertNotEqual(store.background, before.1)
            XCTAssertNotEqual(store.homeStyle, before.2)
            XCTAssertNotEqual(store.playerStyle, before.3)
            XCTAssertNotEqual(store.libraryAppearance, before.4)
            XCTAssertFalse([ThemeID.system, .adaptive, .custom, .studio].contains(store.theme))
            XCTAssertNil(store.experience)
        }
    }

    @MainActor
    func testStorePersistsAndResets() {
        let defaults = scratchDefaults()
        let store = AppearanceStore(defaults: defaults)
        store.theme = .ocean
        store.playerStyle = .vinyl
        store.homeStyle = .artistFirst
        store.livingLyrics = false
        let reloaded = AppearanceStore(defaults: defaults)
        XCTAssertEqual(reloaded.theme, .ocean)
        XCTAssertEqual(reloaded.playerStyle, .vinyl)
        XCTAssertEqual(reloaded.homeStyle, .artistFirst)
        XCTAssertFalse(reloaded.livingLyrics)
        reloaded.reset()
        XCTAssertEqual(AppearanceStore(defaults: defaults).theme, .system)
    }

    /// Every layout follows the theme unless the person turns on Layout colours (Phase 3.0): no
    /// layout pins a scheme by default; with the setting on, the designed-dark ones (Cinematic,
    /// Mosaic Flow) pin dark, and every other Home layout still follows the theme.
    @MainActor
    func testLayoutsFollowTheThemeUnlessLayoutColoursIsOn() {
        let store = AppearanceStore.shared
        let saved = store.layoutColors
        defer { store.layoutColors = saved }
        store.layoutColors = false
        // The terminal layouts are a screen of their own, so they pin their scheme either way.
        for style in HomeStyle.allCases where !style.isTerminal {
            XCTAssertNil(style.scheme, "\(style)")
            XCTAssertTrue(style.followsTheme, "\(style)")
        }
        for style in HomeStyle.terminals { XCTAssertNotNil(style.scheme, "\(style)") }
        for layout in LibraryAppearance.allCases where layout.terminalLook == nil { XCTAssertNil(layout.scheme, "\(layout)") }
        store.layoutColors = true
        for style in HomeStyle.allCases where !style.isTerminal {
            XCTAssertNil(style.scheme, "\(style)")
        }
        XCTAssertEqual(LibraryAppearance.auroraGlass.scheme, .dark)
        XCTAssertNil(LibraryAppearance.standard.scheme)
    }

    /// Each Retro Style sets one whole terminal look, and reads as chosen afterwards.
    @MainActor
    func testARetroStyleSetsTheWholeLook() {
        let store = AppearanceStore(defaults: scratchDefaults())
        XCTAssertEqual(RetroStyle.allCases.map(\.home), HomeStyle.terminals)
        for style in RetroStyle.allCases {
            style.apply(to: store)
            XCTAssertTrue(style.matches(store), "\(style)")
            XCTAssertEqual(style.player, .default, "a Retro Style keeps the standard player")
            XCTAssertNotNil(style.library.terminalLook, "\(style)")
            XCTAssertEqual(store.miniPlayerStyle, .default, "\(style)")
        }
    }

    /// Flags read "YES"/"NO" strings (the launch-argument domain) as well as stored Booleans.
    @MainActor
    func testFlagsReadStringBooleans() {
        let defaults = scratchDefaults()
        defaults.set("YES", forKey: AppearanceStore.Key.layoutColors)
        defaults.set("NO", forKey: AppearanceStore.Key.livingLyrics)
        let store = AppearanceStore(defaults: defaults)
        XCTAssertTrue(store.layoutColors)
        XCTAssertFalse(store.livingLyrics)
        XCTAssertTrue(AppearanceStore(defaults: scratchDefaults()).livingLyrics)
    }

    /// The global background persists and resets; every one but Theme Default replaces the pages' canvas.
    @MainActor
    func testGlobalBackgroundPersistsAndReplacesTheCanvas() {
        let defaults = scratchDefaults()
        let store = AppearanceStore(defaults: defaults)
        XCTAssertEqual(store.background, .themeCanvas)
        XCTAssertFalse(AppBackground.themeCanvas.isGlobal)
        store.background = .silk
        XCTAssertEqual(AppearanceStore(defaults: defaults).background, .silk)
        XCTAssertTrue(AppBackground.silk.isGlobal)
        store.reset()
        XCTAssertEqual(AppearanceStore(defaults: defaults).background, .themeCanvas)
    }

    /// Tokens follow the glass setting: richer glass, a more translucent card and stronger tint.
    func testTokensFollowTheGlassSetting() {
        let theme = AppearanceTheme.resolve(.midnightInk, systemIsDark: true)
        XCTAssertEqual(AppearanceTokens(theme: theme, glass: .reduced).glassTint, 0)
        XCTAssertLessThan(AppearanceTokens(theme: theme, glass: .standard).glassTint,
                          AppearanceTokens(theme: theme, glass: .rich).glassTint)
        XCTAssertEqual(AppearanceTokens(theme: theme, glass: .standard).corner, Space.cardCorner)
    }

    /// No two themes share a palette, and no two layouts or presets share a name or a line.
    func testNothingIsASuperficialDuplicate() {
        let palettes = ThemeID.allCases.filter { ![.system, .adaptive, .custom, .studio].contains($0) }
            .map { AppearanceTheme.resolve($0, systemIsDark: true) }
            .map { "\($0.canvas.hexString)\($0.accent.hexString)" }
        XCTAssertEqual(Set(palettes).count, palettes.count)
        XCTAssertEqual(Set(HomeStyle.allCases.map(\.summary)).count, HomeStyle.allCases.count)
        XCTAssertEqual(Set(PlayerStyle.allCases.map(\.summary)).count, PlayerStyle.allCases.count)
        XCTAssertEqual(Set(LibraryAppearance.allCases.map(\.summary)).count, LibraryAppearance.allCases.count)
        XCTAssertEqual(Set(AppBackground.allCases.map(\.summary)).count, AppBackground.allCases.count)
        XCTAssertEqual(Set(HomeStyle.allCases.map(\.title)).count, HomeStyle.allCases.count)
        XCTAssertEqual(Set(ExperiencePack.allCases.map(\.theme)).count, ExperiencePack.allCases.count)
    }

    /// The Home layout gallery leads with Monthly Pulse, Reel, then Prism, each layout once.
    func testTheHomeLayoutPickerLeadsWithPulseReelPrism() {
        let order = HomeStyle.pickerOrder
        XCTAssertEqual(Array(order.prefix(3)), [.monthlyPulse, .reel, .prism])
        XCTAssertEqual(Set(order).count, order.count)
    }

    /// The originals stay where they were, with their defaults.
    func testOriginalsArePreserved() {
        XCTAssertEqual(HomeStyle.default, .monthlyPulse, "Monthly Pulse opens a new install")
        XCTAssertEqual(PlayerStyle.default, .cinematic)
        XCTAssertEqual(Array(ThemeID.allCases.prefix(10)), [.system, .light, .dark, .oled, .adaptive, .custom, .amethyst, .crimson, .ocean, .emerald])
        XCTAssertEqual(Array(HomeStyle.allCases.prefix(10)), [.reel, .coverflow, .prism] + HomeStyle.terminals + HomeStyle.concepts)
        XCTAssertEqual(HomeStyle.allCases.dropFirst(10).first, .polaroidWall)
        XCTAssertEqual(HomeStyle.allCases.last, .brutalPoster)
        for retired in ["signature", "typeset", "strata", "moodGradient", "chapters", "glassGallery"] {
            XCTAssertEqual(HomeStyle(stored: retired), .default, "\(retired) opens on the default layout")
        }
        XCTAssertEqual(Array(PlayerStyle.allCases.prefix(3)), [.cinematic, .classic, .vinyl])
        XCTAssertEqual(Array(LibraryAppearance.allCases.prefix(3)), [.standard, .auroraGlass, .mosaicFlow])
    }

    /// The still backgrounds, the originals first; black, the dark pictures and the photo pin the
    /// window dark.
    /// Each design line is a whole set of its own parts, and its pack applies exactly those.
    func testEveryDesignLineHasItsOwnParts() {
        for (line, pack) in zip(DesignLine.allCases, ExperiencePack.linePacks) {
            XCTAssertEqual(line.home.line, line)
            XCTAssertEqual(line.player.line, line)
            XCTAssertEqual(line.library.line, line)
            XCTAssertEqual(line.miniPlayer.line, line)
            XCTAssertEqual(line.background.line, line)
            XCTAssertGreaterThanOrEqual(line.themes.count, 3)
            XCTAssertEqual(pack.line, line)
            XCTAssertEqual(pack.theme, line.themes.first)
            XCTAssertEqual(pack.title, line.title)
        }
    }

    func testTheStillBackgrounds() {
        let originals: [AppBackground] = [.themeCanvas, .pureBlack, .silk, .liquidMetal, .liquid, .softBlush, .softLavender, .softMint, .softSky, .artworkAdaptive, .artworkSilk, .artworkLiquid]
        let dark: [AppBackground] = [.violetHaze, .twilightBlur, .liquidViolet, .liquidOcean, .liquidSunset, .midnight, .deepPurple, .sunset, .forest, .starfield, .waves, .grain, .bokeh, .contour, .retroGrid, .vinylRings, .constellation, .sakura, .honeycomb, .rain]
        // The glows sit right after black.
        let glows: [AppBackground] = [.crimsonGlow, .violetGlow, .oceanGlow, .emeraldGlow, .amberGlow, .artworkGlow]
        XCTAssertEqual(AppBackground.allCases, Array(originals.prefix(2)) + glows + originals.dropFirst(2) + dark + DesignLine.allCases.map(\.background) + [.myPhoto])
        XCTAssertEqual(AppBackground.allCases.filter(\.isGlow), glows)
        XCTAssertEqual(AppBackground.allCases.filter(\.isDarkArt), dark)
        XCTAssertEqual(AppBackground.allCases.filter(\.forcesDark), [.pureBlack] + glows + dark + [.myPhoto])
        XCTAssertEqual(AppBackground.allCases.filter(\.followsArtwork), [.artworkGlow, .artworkAdaptive, .artworkSilk, .artworkLiquid])
    }

    /// A chosen photo is kept, sized down, and is there again on the next launch; anything that
    /// isn't a picture is refused.
    @MainActor
    func testThePhotoBackgroundIsKept() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let photo = PhotoBackground(directory: directory, defaults: scratchDefaults())
        XCTAssertNil(photo.image)
        XCTAssertFalse(photo.use(Data("not a picture".utf8)))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let big = UIGraphicsImageRenderer(size: CGSize(width: 3_000, height: 2_000), format: format).jpegData(withCompressionQuality: 0.8) { context in
            UIColor.purple.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 3_000, height: 2_000))
        }
        XCTAssertTrue(photo.use(big))
        XCTAssertEqual(photo.image?.cgImage?.width, PhotoBackground.maxPixels)
        XCTAssertNotNil(PhotoBackground(directory: directory, defaults: scratchDefaults()).image)
    }

    /// Phase 4 migration: the retired moving backgrounds read as their still counterpart, or as
    /// Theme Default, and the new value is written back. Unknown values fall back safely too.
    @MainActor
    func testRetiredBackgroundsMigrate() {
        let cases: [(String, AppBackground)] = [
            ("silkMotion", .silk), ("artworkFusion", .artworkAdaptive), ("liquidMetal", .liquidMetal),
            ("livingAurora", .themeCanvas), ("liquidLava", .themeCanvas), ("oceanFlow", .themeCanvas),
            ("cosmicDrift", .themeCanvas), ("dreamFlow", .themeCanvas), ("pureBlack", .pureBlack), ("nonsense", .themeCanvas),
        ]
        for (stored, expected) in cases {
            let defaults = scratchDefaults()
            defaults.set(stored, forKey: AppearanceStore.Key.background)
            XCTAssertEqual(AppearanceStore(defaults: defaults).background, expected, stored)
            XCTAssertEqual(defaults.string(forKey: AppearanceStore.Key.background), expected.rawValue, "\(stored) rewritten")
        }
        XCTAssertEqual(AppBackground(stored: nil), .themeCanvas)
    }

    /// Phase 4 migration: the retired settings (visual preset, render quality, Living Cover,
    /// background speed) are removed from storage; everything else survives.
    @MainActor
    func testRetiredSettingsAreRemoved() {
        let defaults = scratchDefaults()
        defaults.set("nebulaSwirl", forKey: "appearance.visualPreset")
        defaults.set("high", forKey: "appearance.renderQuality")
        defaults.set(false, forKey: "appearance.livingCover")
        defaults.set(1.4, forKey: "appearance.backgroundSpeed")
        defaults.set("vinyl", forKey: AppearanceStore.Key.playerStyle)
        defaults.set(0.4, forKey: AppearanceStore.Key.backgroundIntensity)
        let store = AppearanceStore(defaults: defaults)
        for key in AppearanceStore.Key.retired { XCTAssertNil(defaults.object(forKey: key), key) }
        XCTAssertEqual(store.playerStyle, .vinyl)
        XCTAssertEqual(store.backgroundTuning.intensity, 0.4)
    }

    /// Brightness and intensity persist, clamp on read and reset.
    @MainActor
    func testBackgroundTuningPersistsClampsAndResets() {
        let defaults = scratchDefaults()
        let store = AppearanceStore(defaults: defaults)
        XCTAssertEqual(store.backgroundTuning, BackgroundTuning())
        store.backgroundTuning = BackgroundTuning(brightness: 0.8, intensity: 0.3)
        XCTAssertEqual(AppearanceStore(defaults: defaults).backgroundTuning, BackgroundTuning(brightness: 0.8, intensity: 0.3))
        defaults.set(9.0, forKey: AppearanceStore.Key.backgroundBrightness)
        XCTAssertEqual(AppearanceStore(defaults: defaults).backgroundTuning.brightness, BackgroundTuning.brightnessRange.upperBound)
        store.reset()
        XCTAssertEqual(AppearanceStore(defaults: defaults).backgroundTuning, BackgroundTuning())
    }

    /// A pack sets every part; changing one part afterwards keeps the rest and the pack no longer matches.
    @MainActor
    func testExperiencePacksApplyPersistAndStayIndependent() {
        let defaults = scratchDefaults()
        let store = AppearanceStore(defaults: defaults)
        for pack in ExperiencePack.allCases {
            pack.apply(to: store)
            XCTAssertTrue(pack.matches(store), "\(pack)")
            let reread = AppearanceStore(defaults: defaults)
            XCTAssertTrue(pack.matches(reread), "\(pack) persisted")
            XCTAssertEqual(reread.experience, pack)
            XCTAssertEqual(ExperiencePack.allCases.filter { $0.matches(store) }, [pack])
        }
        ExperiencePack.stage.apply(to: store)
        store.glassIntensity = ExperiencePack.stage.glass == .rich ? .reduced : .rich
        XCTAssertFalse(ExperiencePack.stage.matches(store))
        XCTAssertEqual(store.homeStyle, .editorialStudio)
        XCTAssertEqual(store.playerStyle, ExperiencePack.stage.player)
        XCTAssertEqual(store.background, .artworkAdaptive)
        XCTAssertEqual(ExperiencePack.recommended, .essential)
        // The recommended pack is the lightest: no global background, reduced glass.
        XCTAssertEqual(ExperiencePack.essential.background, .themeCanvas)
        XCTAssertEqual(ExperiencePack.essential.glass, .reduced)
    }

    /// Each player layout composes the player its own way: no two share the same set of choices.
    @MainActor
    func testPlayerLayoutsAreStructurallyDistinct() {
        // The terminal players replace the whole page, so these sleeve and deck traits don't apply.
        let styles = PlayerStyle.allCases.filter { !$0.drawsOwnPage }
        let signatures = styles.map { style in
            "\(style.sleeveScale)|\(style.sleeveCorner(side: 300))|\(style.sleeveAnchor)|\(style.forcesFullBleed)|\(style.deckOnGlass)|"
                + "\(style.deckOnPanel)|\(style.deckCompact)|\(style.deckHairline)|\(style.drawsSoftSurface)|\(style.skipsMesh)|"
                + "\(style.standsOnBlur)|\(style.spinsSleeve)|\(style.opensLyrics)|\(style.opensQueue)|\(String(describing: style.fixedArtwork))"
        }
        XCTAssertEqual(Set(signatures).count, styles.count, signatures.joined(separator: "\n"))
        // Only Vinyl's record turns; Lyrics First and Queue Focus open their pane.
        XCTAssertEqual(PlayerStyle.allCases.filter(\.spinsSleeve), [.vinyl])
        XCTAssertEqual(PlayerStyle.allCases.filter(\.opensLyrics), [.lyricsFirst])
        XCTAssertEqual(PlayerStyle.allCases.filter(\.opensQueue), [.queueFocus])
        XCTAssertEqual(styles.filter(\.skipsMesh), [.essentialOLED, .typographyFirst])
        // The four upgraded in place keep their stored values under the new names.
        XCTAssertEqual(PlayerStyle(stored: "vinyl").title, "Vinyl Studio")
        XCTAssertEqual(PlayerStyle(stored: "glass").title, "Floating Glass Dock")
        XCTAssertEqual(PlayerStyle(stored: "fullBleed").title, "Immersive Fullscreen")
        XCTAssertEqual(PlayerStyle(stored: "typographyFirst").title, "Typography OLED")
    }

    /// Phase 4 migration: every retired theme and layout reads as its nearest approved one and is
    /// written back; unknown values fall back to the defaults.
    @MainActor
    func testRetiredThemesAndLayoutsMigrate() {
        let themes: [(String, ThemeID)] = [
            ("midnight", .midnightInk), ("pureLiquid", .midnightInk), ("obsidian", .carbon), ("liquidChrome", .titanium),
            ("frost", .nordic), ("spatialGlass", .nordic), ("sunset", .crimson), ("livingCinema", .espresso),
            ("nebulaGlass", .amethyst), ("liquidEmerald", .ocean), ("ocean", .ocean), ("nonsense", .system),
        ]
        let homes: [(String, HomeStyle)] = [
            ("modernLuxury", .editorialStudio), ("editorialBento", .editorialStudio), ("livingCinema", .editorialStudio),
            ("spatialGlass", .coverflow), ("futureGlass", .monthlyPulse), ("cinematic", .monthlyPulse), ("nonsense", .monthlyPulse),
        ]
        let players: [(String, PlayerStyle)] = [
            ("minimal", .essentialOLED), ("immersive", .fullBleed), ("livingCinema", .fullBleed), ("editorial", .typographyFirst),
            ("lyricsFocus", .lyricsFirst), ("auroraGlass", .glass), ("waveform", .classic), ("vinyl", .vinyl), ("nonsense", .cinematic),
        ]
        for (stored, expected) in themes {
            let defaults = scratchDefaults()
            defaults.set(stored, forKey: AppearanceStore.Key.theme)
            XCTAssertEqual(AppearanceStore(defaults: defaults).theme, expected, stored)
            XCTAssertEqual(defaults.string(forKey: AppearanceStore.Key.theme), expected.rawValue, "\(stored) rewritten")
        }
        for (stored, expected) in homes {
            let defaults = scratchDefaults()
            defaults.set(stored, forKey: AppearanceStore.Key.homeStyle)
            XCTAssertEqual(AppearanceStore(defaults: defaults).homeStyle, expected, stored)
            XCTAssertEqual(defaults.string(forKey: AppearanceStore.Key.homeStyle), expected.rawValue, "\(stored) rewritten")
        }
        for (stored, expected) in players {
            let defaults = scratchDefaults()
            defaults.set(stored, forKey: AppearanceStore.Key.playerStyle)
            XCTAssertEqual(AppearanceStore(defaults: defaults).playerStyle, expected, stored)
            XCTAssertEqual(defaults.string(forKey: AppearanceStore.Key.playerStyle), expected.rawValue, "\(stored) rewritten")
        }
    }

    /// The studio panel writes only measured figures, in a fixed form.
    func testStudioFigures() {
        XCTAssertEqual(StudioFigures.format("audio/mp4a-latm"), "AAC")
        XCTAssertEqual(StudioFigures.format("audio/opus"), "OPUS")
        XCTAssertNil(StudioFigures.format(nil))
        XCTAssertEqual(StudioFigures.rate(44100), "44.1 kHz")
        XCTAssertEqual(StudioFigures.rate(48000), "48 kHz")
    }

    /// Player Appearance's backdrop intensity persists, is clamped on read and resets.
    @MainActor
    func testPlayerBackdropIntensityPersistsClampsAndResets() {
        let defaults = scratchDefaults()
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
        XCTAssertNotEqual(PlayerStyle.typographyFirst.sleeveShift(side: 300), .zero)
    }
}

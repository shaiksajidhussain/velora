@testable import BitChord
import BitChordCore
import SwiftUI
import XCTest

/// Font Studio, Lyrics Style Studio and the packs that carry them.
@MainActor
final class TypeAndLyricsTests: XCTestCase {
    func testFontsAndLyricsPersistAndReset() {
        let defaults = scratchDefaults()
        let store = AppearanceStore(defaults: defaults)
        store.fonts.ui = .rounded
        store.fonts.titles = .editorial
        store.fonts.uiSize = 1
        store.lyrics = LyricsLayout.karaoke.preset
        let again = AppearanceStore(defaults: defaults)
        XCTAssertEqual(again.fonts.ui, .rounded)
        XCTAssertEqual(again.fonts.titles, .editorial)
        XCTAssertEqual(again.fonts.uiSize, 1)
        XCTAssertEqual(again.lyrics, LyricsLayout.karaoke.preset)
        again.reset()
        XCTAssertEqual(again.fonts, FontOptions())
        XCTAssertEqual(again.lyrics, LyricsOptions())
    }

    /// A launch argument or another build's file arrives as a JSON string.
    func testOptionsReadFromAJSONString() {
        let defaults = scratchDefaults()
        defaults.set(#"{"ui":"futuristic","titles":"serif","titleScale":9}"#, forKey: AppearanceStore.Key.fonts)
        defaults.set(#"{"layout":"immersive","align":"centre","font":"nope"}"#, forKey: AppearanceStore.Key.lyrics)
        let store = AppearanceStore(defaults: defaults)
        XCTAssertEqual(store.fonts.ui, .futuristic)
        XCTAssertEqual(store.fonts.titles, .serif)
        XCTAssertEqual(store.fonts.titleScale, FontOptions.titleScaleRange.upperBound, "out of range is clamped")
        XCTAssertEqual(store.lyrics.layout, .immersive)
        XCTAssertEqual(store.lyrics.align, .centre)
        XCTAssertEqual(store.lyrics.font, .modern, "an unknown face falls back on its own")
    }

    func testEveryLayoutPresetIsDistinctAndNamesItself() {
        let presets = LyricsLayout.allCases.map(\.preset)
        XCTAssertEqual(Set(presets).count, LyricsLayout.allCases.count)
        for layout in LyricsLayout.allCases { XCTAssertEqual(layout.preset.layout, layout) }
        XCTAssertEqual(LyricsLayout.appleMusic.preset, LyricsOptions(), "the default is today's look")
    }

    func testLyricOptionsShapeTheTypeface() {
        var options = LyricsLayout.immersive.preset
        options.scale = 1.2
        let face = options.applied(to: .synced, lead: true)
        XCTAssertEqual(face.size, (LyricTypeface.synced.size * 1.2).rounded())
        XCTAssertTrue(face.centred)
        XCTAssertEqual(face.family, .modern)
        let sub = options.applied(to: .sub, lead: false)
        XCTAssertEqual(sub.weight, LyricTypeface.sub.weight, "only the lead line takes the chosen weight")
        // Further lines fade more in Immersive; the sung line never does.
        XCTAssertLessThan(options.dimmed(0.7, active: false), 0.7)
        XCTAssertEqual(options.dimmed(1, active: true), 1)
    }

    func testEveryFaceResolves() {
        for family in FontFamily.allCases {
            let font = family.uiFont(size: 20, weight: .bold)
            XCTAssertEqual(font.pointSize, 20)
        }
        XCTAssertEqual(FontFamily.editorial.uiFont(size: 20, weight: .bold).familyName, "Didot")
        XCTAssertEqual(FontFamily.futuristic.uiFont(size: 20, weight: .regular).familyName, "Futura")
    }

    func testInterfaceSizeStepsStayOutOfAccessibilitySizes() {
        var fonts = FontOptions()
        XCTAssertEqual(fonts.typeSize(from: .large), .medium, "the app's own size is a step under the system's")
        XCTAssertEqual(fonts.typeSize(from: .accessibility2), .accessibility2)
        fonts.uiSize = 2
        XCTAssertEqual(fonts.typeSize(from: .large), .xLarge)
        XCTAssertEqual(fonts.typeSize(from: .xxxLarge), .xxxLarge)
        XCTAssertEqual(fonts.typeSize(from: .accessibility2), .accessibility2, "never shrinks a reader's accessibility size")
        fonts.uiSize = -2
        XCTAssertEqual(fonts.typeSize(from: .large), .xSmall)
    }

    func testUntouchedTitlesKeepEachPlaceItsOwnFont() {
        XCTAssertFalse(FontOptions().titlesCustomised)
        var fonts = FontOptions()
        fonts.titles = .rounded
        XCTAssertTrue(fonts.titlesCustomised)
    }

    func testPacksCarryFontsAndLyricsAndOldPacksLeaveThemAlone() throws {
        let store = AppearanceStore(defaults: scratchDefaults())
        store.fonts.titles = .serif
        store.lyrics = LyricsLayout.cinematic.preset
        let pack = CustomPack.capture(store, name: "Night")
        let data = AppearanceArchive.encode(packs: [pack])
        let read = try AppearanceArchive.decode(data).packs[0]
        XCTAssertEqual(read.fonts?.titles, .serif)
        XCTAssertEqual(read.lyrics?.layout, .cinematic)

        store.resetFonts(); store.resetLyrics()
        read.apply(to: store)
        XCTAssertEqual(store.fonts.titles, .serif)
        XCTAssertEqual(store.lyrics, LyricsLayout.cinematic.preset)
        XCTAssertTrue(read.matches(store))

        // A pack saved before the studios: no fonts or lyrics in its JSON.
        var old = pack
        old.fonts = nil
        old.lyrics = nil
        let json = String(decoding: AppearanceArchive.encode(packs: [old]), as: UTF8.self)
        XCTAssertFalse(json.contains("\"lyrics\""))
        let oldRead = try AppearanceArchive.decode(Data(json.utf8)).packs[0]
        store.lyrics = LyricsLayout.karaoke.preset
        oldRead.apply(to: store)
        XCTAssertEqual(store.lyrics, LyricsLayout.karaoke.preset, "an older pack leaves the lyrics as they are")
        XCTAssertTrue(oldRead.matches(store))
    }

    /// Random is for the look: the person's fonts and lyrics style stay exactly as they set them.
    func testRandomLeavesFontsAndLyricsAlone() {
        let store = AppearanceStore(defaults: scratchDefaults())
        store.fonts.ui = .rounded
        store.fonts.titles = .editorial
        var lyrics = LyricsLayout.karaoke.preset
        lyrics.scale = 1.1
        store.lyrics = lyrics
        let fonts = store.fonts
        for _ in 0..<20 {
            RandomLook.apply(to: store)
            XCTAssertEqual(store.fonts, fonts)
            XCTAssertEqual(store.lyrics, lyrics)
        }
    }

    func testTheEightExpressiveLayoutsAreTheirOwnFamilyAndStored() {
        let four: [HomeStyle] = [.shortcutGrid, .moodGradient, .storyRings, .neonNight, .dailyMixTiles, .magazineCover, .vinylWall, .minimalMono]
        XCTAssertEqual(four.map(\.rawValue), ["shortcutGrid", "moodGradient", "storyRings", "neonNight", "dailyMixTiles", "magazineCover", "vinylWall", "minimalMono"], "the stored names Android reads")
        for style in four {
            XCTAssertTrue(style.isAesthetic)
            XCTAssertFalse(style.isStreaming || style.isPremium || style.isObject || style.isStudio)
            XCTAssertEqual(HomeStyle(stored: style.rawValue), style)
        }
        XCTAssertEqual(HomeStyle.allCases.filter(\.isAesthetic), four)
    }

    func testNewHomeLayoutsAreGroupedAndStored() {
        for style in [HomeStyle.spotlight, .chapters, .typeset, .glassGallery] {
            XCTAssertTrue(style.isPremium)
            XCTAssertFalse(style.isObject || style.isStudio)
            XCTAssertEqual(HomeStyle(stored: style.rawValue), style)
            XCTAssertFalse(style.summary.isEmpty)
        }
        XCTAssertTrue(HomeStyle.spotlight.drawsWholeFeed)
        XCTAssertTrue(HomeStyle.chapters.snapsToShelves)
        XCTAssertFalse(HomeStyle.cardDeck.snapsToShelves)
        for style in [HomeStyle.topPicks, .quickPicks] {
            XCTAssertTrue(style.isStreaming)
            XCTAssertFalse(style.isPremium || style.isObject || style.isStudio)
            XCTAssertEqual(HomeStyle(stored: style.rawValue), style)
        }
    }

    /// Quick Picks lays songs out as row columns and everything else as covers.
    func testQuickPicksTellsSongsFromCollections() {
        let song = ShelfItem(title: "A", subtitle: "Song • X", thumbnailUrl: nil, videoId: "v1", browseId: nil)
        let album = ShelfItem(title: "B", subtitle: "Album • Y", thumbnailUrl: nil, videoId: nil, browseId: "b1")
        XCTAssertTrue(HomeShelf(title: "s", items: [song, song, album]).isMostlySongs)
        XCTAssertFalse(HomeShelf(title: "a", items: [album, album, song]).isMostlySongs)
        XCTAssertFalse(HomeShelf(title: "e", items: []).isMostlySongs)
    }
}

@MainActor
final class LyricCentringTests: XCTestCase {
    func testCentredTypefaceCentresTheRow() {
        var face = LyricTypeface.synced
        face.centred = true
        let layout = LyricTextLayout(text: "Short line", typeface: face, width: 360)
        let row = layout.rows[0]
        XCTAssertEqual((row.left + row.right) / 2, 180, accuracy: 2, "left \(row.left) right \(row.right)")
    }
}

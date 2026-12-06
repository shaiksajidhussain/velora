import BitChordCore
import XCTest
@testable import BitChord

/// Home Studio: the listener's own Home, section by section.
@MainActor
final class HomeStudioTests: XCTestCase {
    private func shelf(_ title: String, _ ids: [String]) -> HomeShelf {
        HomeShelf(title: title, items: ids.map { ShelfItem(title: $0, subtitle: "", thumbnailUrl: nil, videoId: $0, browseId: nil) })
    }

    private func artist(_ id: String) -> ShelfItem {
        ShelfItem(title: id, subtitle: "Artist", thumbnailUrl: nil, videoId: nil, browseId: id)
    }

    private var feed: [HomeShelf] {
        [shelf("Recents", ["r1"]), shelf("India's biggest hits", ["h1"]), shelf("Mixed for you", ["m1"]),
         HomeShelf(title: "Recommended artists", items: [artist("UCa"), artist("UCb"), artist("UCa")]),
         shelf("New releases", ["n1"]), shelf("Trending community playlists", ["t1"])]
    }

    func testTheDefaultSectionsLeadInTheirOrderAndTheRestFollows() {
        var config = HomeStudioConfig()
        config.enabled = true
        let liked = shelf("Liked songs", ["l1"])
        let arranged = HomeStudioArrangement.arrange(config, liked: liked, shelves: feed)

        XCTAssertEqual(arranged.placed.map(\.entry.section), [.liked, .featured, .recents, .madeForYou, .artists])
        XCTAssertEqual(arranged.placed.map(\.shelf.title), ["Liked songs", "India's biggest hits", "Recents", "Mixed for you", "Artists For You"])
        XCTAssertEqual(arranged.placed.map(\.entry.style), [.compactGrid, .cinematicHero, .carousel, .bento, .portraits])
        // Artists come from across the feed, each once.
        XCTAssertEqual(arranged.placed[4].shelf.items.compactMap(\.browseId), ["UCa", "UCb"])
        // Discover is off by default, so New releases stays in the feed underneath.
        // The feed's artists shelf became the section; Discover is off by default, so New releases
        // stays in the feed underneath.
        XCTAssertEqual(arranged.rest.map(\.title), ["New releases", "Trending community playlists"])
    }

    func testDiscoverTakesNewMusicAndASectionWithNothingIsLeftOut() {
        var config = HomeStudioConfig()
        config.sections = config.sections.map { var e = $0; e.on = true; return e }
        let arranged = HomeStudioArrangement.arrange(config, liked: nil, shelves: feed)

        XCTAssertFalse(arranged.placed.contains { $0.entry.section == .liked }, "signed out: no likes, no empty section")
        XCTAssertEqual(arranged.placed.first { $0.entry.section == .discover }?.shelf.title, "New releases")
        XCTAssertFalse(arranged.rest.contains { $0.title == "New releases" }, "a placed shelf isn't drawn twice")
    }

    func testRecentsSwitchedOffIsGoneAndFeaturedNeverTakesIt() {
        var config = HomeStudioConfig()
        config.sections = config.sections.map { var e = $0; if e.section == .recents { e.on = false }; return e }
        let arranged = HomeStudioArrangement.arrange(config, liked: nil, shelves: feed)

        XCTAssertEqual(arranged.placed.first { $0.entry.section == .featured }?.shelf.title, "India's biggest hits")
        XCTAssertFalse(arranged.placed.contains { $0.shelf.title == "Recents" })
        XCTAssertFalse(arranged.rest.contains { $0.title == "Recents" })
    }

    func testTheOrderIsTheListenersEvenWithFeaturedLast() {
        var config = HomeStudioConfig()
        config.move(from: IndexSet(integer: 1), to: config.sections.count) // Featured to the end
        let arranged = HomeStudioArrangement.arrange(config, liked: nil, shelves: feed)
        XCTAssertEqual(arranged.placed.last?.entry.section, .featured)
        XCTAssertEqual(arranged.placed.last?.shelf.title, "India's biggest hits", "Featured still gets the feed's lead shelf")
    }

    func testAStoredStudioKeepsEverySectionOnceAndSurvivesAnUnknownEntry() throws {
        let json = """
        {"enabled":true,"sections":[{"section":"discover","style":"mosaic","on":true},
         {"section":"someday","style":"carousel","on":true},{"section":"discover","style":"bento","on":false},
         {"section":"liked","style":"carousel","on":true}]}
        """
        let config = try JSONDecoder().decode(HomeStudioConfig.self, from: Data(json.utf8)).sanitised()
        XCTAssertTrue(config.enabled)
        XCTAssertEqual(config.sections.map(\.section), [.discover, .liked, .featured, .recents, .madeForYou, .artists, .more])
        XCTAssertEqual(config.sections[0].style, .mosaic, "the first copy of a section wins")
        XCTAssertFalse(config.sections[2].on, "a section the stored studio lacked arrives switched off")
        XCTAssertTrue(config.sections[6].on, "More Music, the rest of the feed, keeps showing for a stored studio")
    }

    func testChoosingALayoutPutsTheCustomHomeAway() {
        let store = AppearanceStore(defaults: UserDefaults(suiteName: "HomeStudioTests-\(UUID())")!)
        store.homeStudio.enabled = true
        store.homeStyle = .cinematic
        XCTAssertFalse(store.homeStudio.enabled)
    }

    func testEveryHomeLayoutIsAStyleAndStoredByItsName() throws {
        XCTAssertEqual(HomeSectionStyle.layoutStyles.count, HomeStyle.allCases.count)
        XCTAssertEqual(HomeSectionStyle.layout(.neonNight).layout, .neonNight)
        XCTAssertEqual(HomeSectionStyle.layout(.vinylWall).raw, "vinylWall", "the name Android reads")
        XCTAssertNil(HomeSectionStyle.bento.layout, "the six studio styles aren't layouts")
        var config = HomeStudioConfig()
        config.sections[0].style = .layout(.magazineCover)
        let data = try JSONEncoder().encode(config)
        let back = try JSONDecoder().decode(HomeStudioConfig.self, from: data)
        XCTAssertEqual(back.sections[0].style, .layout(.magazineCover))
        XCTAssertTrue(String(decoding: data, as: UTF8.self).contains("\"magazineCover\""))
    }

    func testMoreMusicIsTheRestOfTheFeedWhereItSits() {
        var config = HomeStudioConfig()
        config.enabled = true
        let arranged = HomeStudioArrangement.arrange(config, liked: nil, shelves: feed)
        XCTAssertEqual(arranged.more?.section, .more)
        // Default order: Liked (signed out, so left out), Featured, Recents, Made For You, Artists.
        XCTAssertEqual(arranged.moreAt, arranged.placed.count, "More Music is last by default")
        config.move(from: IndexSet(integer: config.sections.count - 1), to: 1) // after Liked
        let early = HomeStudioArrangement.arrange(config, liked: nil, shelves: feed)
        XCTAssertEqual(early.moreAt, 0, "Liked is empty here, so nothing placed comes before it")
        config.sections[config.sections.firstIndex { $0.section == .more }!].on = false
        XCTAssertNil(HomeStudioArrangement.arrange(config, liked: nil, shelves: feed).more)
    }

    func testShufflingGivesEveryOnSectionANewStyleAndLeavesTheRestAlone() {
        var config = HomeStudioConfig()
        config.sections[1].on = false
        let before = config
        var generator = SystemRandomNumberGenerator()
        config.shuffleStyles(using: &generator)
        for (old, new) in zip(before.sections, config.sections) {
            XCTAssertEqual(old.section, new.section, "the order is kept")
            XCTAssertEqual(old.on, new.on, "what shows is kept")
            if old.on { XCTAssertNotEqual(old.style, new.style, "\(old.section) got a new style") } else { XCTAssertEqual(old.style, new.style) }
        }
    }
}

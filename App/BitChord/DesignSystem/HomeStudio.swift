import BitChordCore
import Foundation

// Home Studio: a Home of your own. Instead of one of the 34 layouts drawing the whole feed, the
// listener picks which sections lead the page, in what order, and how each one is drawn. Whatever
// the studio doesn't place (the rest of YouTube Music's feed) follows underneath as plain rows,
// so Home never runs dry. The same configuration, and the same code for it, exists on Android.

/// A section Home Studio can place.
enum HomeSection: String, Codable, CaseIterable, Identifiable, Sendable {
    case liked, featured, recents, madeForYou, artists, discover

    var id: String { rawValue }

    var title: String {
        switch self {
        case .liked: "Liked Songs"
        case .featured: "Featured Music"
        case .recents: "Recently Played"
        case .madeForYou: "Made For You"
        case .artists: "Artists For You"
        case .discover: "Discover"
        }
    }

    var symbol: String {
        switch self {
        case .liked: "heart.fill"
        case .featured: "sparkles"
        case .recents: "clock.arrow.circlepath"
        case .madeForYou: "person.crop.circle.badge.checkmark"
        case .artists: "music.mic"
        case .discover: "safari"
        }
    }

    /// Where its music comes from, said plainly under its name in the studio.
    var source: String {
        switch self {
        case .liked: "Your Liked Music (signed in)"
        case .featured: "The top of your YouTube Music feed"
        case .recents: "What you played last (signed in)"
        case .madeForYou: "Your mixes and quick picks"
        case .artists: "Artists from across your feed"
        case .discover: "New releases and charts"
        }
    }
}

/// How a section is drawn.
enum HomeSectionStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case compactGrid, cinematicHero, carousel, bento, portraits, mosaic

    var id: String { rawValue }

    var title: String {
        switch self {
        case .compactGrid: "Compact grid"
        case .cinematicHero: "Cinematic hero"
        case .carousel: "Horizontal carousel"
        case .bento: "Bento grid"
        case .portraits: "Circular portraits"
        case .mosaic: "Mosaic"
        }
    }

    var symbol: String {
        switch self {
        case .compactGrid: "square.grid.3x3"
        case .cinematicHero: "film"
        case .carousel: "rectangle.split.3x1"
        case .bento: "square.grid.2x2"
        case .portraits: "person.2.circle"
        case .mosaic: "rectangle.3.group"
        }
    }
}

/// One row of the studio: a section, whether it shows, and how.
struct HomeStudioEntry: Codable, Hashable, Identifiable, Sendable {
    var section: HomeSection
    var style: HomeSectionStyle
    var on: Bool

    var id: HomeSection { section }
}

/// The listener's Home Studio. `enabled` puts it on Home in place of the chosen layout.
struct HomeStudioConfig: Codable, Hashable, Sendable {
    var enabled = false
    var sections: [HomeStudioEntry] = Self.defaultSections

    static let defaultSections: [HomeStudioEntry] = [
        .init(section: .liked, style: .compactGrid, on: true),
        .init(section: .featured, style: .cinematicHero, on: true),
        .init(section: .recents, style: .carousel, on: true),
        .init(section: .madeForYou, style: .bento, on: true),
        .init(section: .artists, style: .portraits, on: true),
        .init(section: .discover, style: .mosaic, on: false),
    ]

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        enabled = (try? c.decode(Bool.self, forKey: .enabled)) ?? false
        // An entry this version can't read is dropped rather than failing the whole studio.
        let raw = (try? c.decode([Lenient].self, forKey: .sections)) ?? []
        sections = raw.compactMap(\.entry)
    }

    private struct Lenient: Decodable {
        let entry: HomeStudioEntry?
        init(from decoder: Decoder) throws { entry = try? HomeStudioEntry(from: decoder) }
    }

    /// Every section exactly once: the stored order first, any section it lacks (one added by a
    /// later version) after it, in the default style and switched off.
    func sanitised() -> HomeStudioConfig {
        var copy = self
        var seen = Set<HomeSection>()
        copy.sections = sections.filter { seen.insert($0.section).inserted }
        for entry in Self.defaultSections where !seen.contains(entry.section) {
            copy.sections.append(HomeStudioEntry(section: entry.section, style: entry.style, on: false))
        }
        return copy
    }

    mutating func move(from source: IndexSet, to destination: Int) {
        sections.move(fromOffsets: source, toOffset: destination)
    }
}

/// Which shelf fills each section, from what Home has loaded.
enum HomeStudioArrangement {
    struct Placed: Identifiable {
        let entry: HomeStudioEntry
        let shelf: HomeShelf
        var id: HomeSection { entry.section }
    }

    /// The sections that are on and have music, in the studio's order, and the feed's shelves no
    /// section took (drawn after them). A section with nothing to show is left out, never drawn empty.
    static func arrange(_ config: HomeStudioConfig, liked: HomeShelf?, shelves: [HomeShelf]) -> (placed: [Placed], rest: [HomeShelf]) {
        var pool = shelves.filter { !$0.items.isEmpty }
        func take(_ matches: (HomeShelf) -> Bool) -> HomeShelf? {
            guard let index = pool.firstIndex(where: matches) else { return nil }
            return pool.remove(at: index)
        }
        let isRecents: (HomeShelf) -> Bool = { $0.title.caseInsensitiveCompare("Recents") == .orderedSame }
        // The named sections claim their shelves first, so "Featured" (the first shelf left) can't
        // take a shelf another section is built from, whatever order the studio lists them in.
        let enabled = config.sections.filter(\.on)
        var claimed: [HomeSection: HomeShelf] = [:]
        if enabled.contains(where: { $0.section == .recents }) { claimed[.recents] = take(isRecents) }
        if enabled.contains(where: { $0.section == .madeForYou }) {
            claimed[.madeForYou] = take { matchesAny($0.title, madeForYouWords) }
        }
        if enabled.contains(where: { $0.section == .discover }) {
            claimed[.discover] = take { matchesAny($0.title, discoverWords) }
        }
        // Recents never stands in for Featured: it is its own section.
        if enabled.contains(where: { $0.section == .featured }) { claimed[.featured] = take { !isRecents($0) } }
        if enabled.contains(where: { $0.section == .artists }) {
            // A shelf of artists in the feed becomes the section (and leaves the feed); otherwise
            // the artists are gathered from every shelf.
            let source = take { shelf in shelf.items.allSatisfy(isArtist) }.map { [$0] } ?? shelves
            claimed[.artists] = artistsShelf(from: source)
        }
        if enabled.contains(where: { $0.section == .liked }), let liked, !liked.items.isEmpty { claimed[.liked] = liked }

        let placed = enabled.compactMap { entry in claimed[entry.section].map { Placed(entry: entry, shelf: $0) } }
        // Recents switched off stays off: it isn't handed back to the feed underneath.
        let rest = pool.filter { !isRecents($0) }
        return (placed, rest)
    }

    static let madeForYouWords = ["for you", "mix", "quick picks", "listen again", "made for"]
    static let discoverWords = ["new release", "new albums", "albums & singles", "trending", "chart", "explore", "discover", "new music"]

    private static func matchesAny(_ title: String, _ words: [String]) -> Bool {
        let lowered = title.lowercased()
        return words.contains { lowered.contains($0) }
    }

    /// A card that opens an artist's channel.
    static func isArtist(_ item: ShelfItem) -> Bool {
        item.videoId == nil && item.browseId?.hasPrefix("UC") == true
    }

    /// The artists in these shelves, each once.
    static func artistsShelf(from shelves: [HomeShelf]) -> HomeShelf? {
        var seen = Set<String>()
        let artists = shelves.flatMap(\.items).filter { item in
            guard isArtist(item), let id = item.browseId else { return false }
            return seen.insert(id).inserted
        }
        guard !artists.isEmpty else { return nil }
        return HomeShelf(title: HomeSection.artists.title, items: Array(artists.prefix(20)))
    }
}

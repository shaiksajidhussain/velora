import VeloraCore
import InnerTube
import Observation
import PlaybackQueue
import SwiftUI

// Home's "Top Picks for You", signed in (ports the Android app's TopPicks): the listener's own
// station, a mood for the time of day, then cards from the artists they play and their mixes. The
// station and mood are there at once; the rest join the end of the row as their requests answer.

/// A mood and the YouTube Music category it plays from (TopPickMood in the Android app).
enum TopPickMood: CaseIterable, Sendable {
    case energy, relax, feelingBlue, feelGood, focus, heartbreak, love

    static let categoryBrowseId = "FEmusic_moods_and_genres_category"

    var params: String {
        switch self {
        case .energy: "ggMPOg1uX2lRZUZiMnNrQnJW"
        case .relax: "ggMPOg1uX1JOQWZFeDByc2Jm"
        case .feelingBlue, .heartbreak: "ggMPOg1uX0JLQ0gySWZKZVY1"
        case .feelGood: "ggMPOg1uXzZQbDB5eThLRTQ3"
        case .focus: "ggMPOg1uX0NvNGNhWThMYWRh"
        case .love: "ggMPOg1uX0FzQ2FhZWtUY211"
        }
    }

    /// Steers moods that share a category to the shelves that fit.
    var shelfWords: [String] {
        switch self {
        case .relax: ["unwind", "peaceful", "relaxing", "laidback"]
        case .feelingBlue: ["sad", "melanchol", "lonely"]
        case .heartbreak: ["heartbreak", "breakup", "break-up", "broken", "heartache"]
        default: []
        }
    }

    var title: String {
        switch self {
        case .energy: "Energy"
        case .relax: "Relax"
        case .feelingBlue: "Feeling Blue"
        case .feelGood: "Feel Good"
        case .focus: "Focus"
        case .heartbreak: "Heartbreak"
        case .love: "Love"
        }
    }

    var symbol: String {
        switch self {
        case .energy: "bolt.fill"
        case .relax: "leaf.fill"
        case .feelingBlue: "cloud.rain.fill"
        case .feelGood: "sun.max.fill"
        case .focus: "scope"
        case .heartbreak: "heart.slash.fill"
        case .love: "heart.fill"
        }
    }

    var colors: [Color] {
        switch self {
        case .energy: [.orange, .red]
        case .relax: [.teal, .blue]
        case .feelingBlue: [.indigo, .blue]
        case .feelGood: [.yellow, .orange]
        case .focus: [.mint, .teal]
        case .heartbreak: [.purple, .indigo]
        case .love: [.pink, .red]
        }
    }

    /// The moods that suit an hour of the day.
    static func suiting(hour: Int) -> [TopPickMood] {
        switch hour {
        case 5...8: [.energy, .feelGood, .focus]
        case 9...11: [.focus, .feelGood, .energy]
        case 12...16: [.feelGood, .focus, .energy, .relax]
        case 17...19: [.energy, .feelGood, .relax]
        case 20...22: [.love, .relax, .heartbreak, .feelGood]
        default: [.relax, .feelingBlue, .heartbreak, .love]
        }
    }

    /// Shelf names that belong to the listener's own scene.
    static func regionHints(_ region: String?) -> [String] {
        switch region {
        case "IN": ["bollywood", "indian", "hindi", "punjabi", "desi"]
        case "PK": ["pakistani", "urdu", "punjabi"]
        case "KR": ["k-pop", "korean"]
        case "JP": ["j-pop", "japanese"]
        case "BR": ["brazil", "sertanejo", "funk"]
        case "MX", "ES", "AR", "CO", "CL", "PE": ["latin", "latino", "reggaeton"]
        default: []
        }
    }
}

struct TopPick: Identifiable, Sendable {
    enum Kind: Sendable, Equatable {
        case station
        /// The yearly rewrap: opens Replay.
        case replay
        case mood(TopPickMood)
        /// Opens the album or single.
        case latestRelease(browseId: String)
        /// The radio off the artist's top song.
        case artistAndSimilar(seed: String)
        /// The artist's own songs, shuffled.
        case featuredArtist(songsBrowseId: String?, songs: [Song])
        case mix(browseId: String, shuffled: Bool)
        /// Music the listener hasn't played: Discover Mix when the account has one, else the radio
        /// off their top artist's song, minus everything already in their history.
        case discovery(browseId: String?, seed: String?, artist: String?)
    }

    let id: String
    let kind: Kind
    let eyebrow: String
    /// Empty for the station, which the row names after the listener.
    var title = ""
    var image: String?
    /// Real covers for a collage card (Station, Discovery); empty until the row has loaded.
    var covers: [String] = []
}

enum TopPicks {
    /// The cards that need no request.
    static func openers(mood: TopPickMood) -> [TopPick] {
        [TopPick(id: "station", kind: .station, eyebrow: "Made for You"),
         TopPick(id: "mood", kind: .mood(mood), eyebrow: "Mood for You", title: mood.title)]
    }

    /// The listener's artists, most played first; recent plays count a little more.
    static func rankedArtists(_ history: [Song]) -> [String] {
        var scores: [String: Double] = [:]
        var order: [String] = []
        for (index, song) in history.enumerated() {
            guard let id = song.artistId, id.hasPrefix("UC") else { continue }
            if scores[id] == nil { order.append(id) }
            scores[id, default: 0] += 1 + 0.5 * (1 - Double(index) / Double(history.count))
        }
        return order.sorted { scores[$0, default: 0] > scores[$1, default: 0] }
    }

    /// The newest release among the artists' pages: newest year, a single ahead of an album.
    static func latestRelease(_ artists: [ArtistPage]) -> TopPick? {
        var best: (year: Int, single: Int, artist: String, item: ShelfItem)?
        for page in artists {
            for item in page.sections.compactMap(\.items.first) where item.browseId?.hasPrefix("MPRE") == true {
                let year = item.subtitle.matches(of: #/\b(?:19|20)\d\d\b/#).last.flatMap { Int($0.output) } ?? 0
                let single = item.subtitle.contains(#/\b(?:Single|EP)\b/#) ? 1 : 0
                if best.map({ (year, single) > ($0.year, $0.single) }) ?? true {
                    best = (year, single, page.name ?? "", item)
                }
            }
        }
        guard let best, let id = best.item.browseId else { return nil }
        return TopPick(id: "release", kind: .latestRelease(browseId: id),
                       eyebrow: best.artist.isEmpty ? "New Release" : "New from \(best.artist)",
                       title: best.item.title, image: best.item.thumbnailUrl)
    }

    /// The cards after the openers, from the artists' pages and the account's mixes. A card with
    /// nothing behind it is left out.
    static func extras(artists: [ArtistPage], mixes: [ShelfItem]) -> [TopPick] {
        var cards: [TopPick] = []
        if let release = latestRelease(artists) { cards.append(release) }
        for (index, page) in artists.enumerated() {
            guard let name = page.name, !name.isEmpty else { continue }
            if index == 1 {
                if page.moreSongsBrowseId != nil || !page.songs.isEmpty {
                    cards.append(TopPick(id: "featured-\(name)",
                                         kind: .featuredArtist(songsBrowseId: page.moreSongsBrowseId, songs: page.songs),
                                         eyebrow: "Featured Artist", title: name, image: page.thumbnailUrl))
                }
            } else if let seed = page.songs.first?.videoId {
                cards.append(TopPick(id: "similar-\(name)", kind: .artistAndSimilar(seed: seed),
                                     eyebrow: "Featuring \(name)", title: "\(name) & Similar", image: page.thumbnailUrl))
            }
        }
        for (word, shuffled) in [("new release", false), ("supermix", true)] {
            guard let mix = mixes.first(where: { $0.title.lowercased().contains(word) }), let id = mix.browseId else { continue }
            cards.append(TopPick(id: "mix-\(word)", kind: .mix(browseId: id, shuffled: shuffled),
                                 eyebrow: "Made for You", title: mix.title, image: mix.thumbnailUrl))
        }
        if let discover = mixes.first(where: { $0.title.lowercased().contains("discover") })?.browseId {
            cards.append(TopPick(id: "discovery", kind: .discovery(browseId: discover, seed: nil, artist: nil),
                                 eyebrow: "Made for You", title: "Discovery Station"))
        } else if let page = artists.first, let seed = page.songs.first?.videoId {
            cards.append(TopPick(id: "discovery", kind: .discovery(browseId: nil, seed: seed, artist: page.name),
                                 eyebrow: "Made for You", title: "Discovery Station"))
        }
        return cards
    }

    static func isMix(_ item: ShelfItem) -> Bool {
        guard let id = item.browseId else { return false }
        return id.hasPrefix("VLRDTMAK") || id.hasPrefix("RDTMAK")
    }

    /// A station's length.
    static let stationSize = 60

    /// "Asha's Station", or "Your Station" when the account has no name.
    static func stationTitle(_ name: String?) -> String {
        let name = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? "Your Station" : "\(name)'s Station"
    }

    /// Played and liked songs only, each once, in a new order every time.
    static func stationSongs(history: [Song], liked: [Song]) -> [Song] {
        var seen = Set<String>()
        let old = (history + liked).filter { seen.insert($0.videoId).inserted }
        return Array(old.shuffled().prefix(stationSize))
    }

    /// The queue a card starts; empty when it can't be built.
    static func queue(_ pick: TopPick, from repository: YTMusicRepository) async -> [Song] {
        switch pick.kind {
        case .station:
            async let history = try? repository.history()
            async let liked = try? repository.browseSongs(browseId: YTMusicRepository.likedMusicBrowseId).songs
            return stationSongs(history: await history ?? [], liked: await liked ?? [])
        case .mood(let mood):
            return withoutRepeats(await moodSongs(mood, from: repository))
        case .latestRelease, .replay:
            return []
        case .artistAndSimilar(let seed):
            return withoutRepeats((try? await repository.radio(videoId: seed)) ?? [])
        case .featuredArtist(let browseId, let songs):
            if let browseId, let all = try? await repository.browseSongs(browseId: browseId).songs, !all.isEmpty {
                return withoutRepeats(all.shuffled())
            }
            return withoutRepeats(songs.shuffled())
        case .mix(let browseId, let shuffled):
            let songs = (try? await repository.browseSongs(browseId: browseId).songs) ?? []
            return shuffled ? songs.shuffled() : songs
        case .discovery(let browseId, let seed, let artist):
            async let history = try? repository.history()
            let candidates: [Song]
            if let browseId {
                candidates = (try? await repository.browseSongs(browseId: browseId).songs) ?? []
            } else if let seed {
                candidates = (try? await repository.radio(videoId: seed)) ?? []
            } else {
                candidates = []
            }
            return withoutRepeats(discovered(candidates, heard: await history ?? [], artist: artist))
        }
    }

    /// YouTube Music lists a song twice when it has an album track and a video upload: another
    /// video id, the same title, an artist in common (in any order), a length a few seconds apart.
    /// Keeps the first of each. A different title ("Tu Mil Jaaye" and "Tu Mil Jaaye (From "KING")")
    /// is a different song.
    static func withoutRepeats(_ songs: [Song]) -> [Song] {
        func plain(_ text: String) -> String {
            String(text.lowercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
        }
        struct Seen { var title: String; var artists: Set<String>; var seconds: Int? }
        var kept: [Seen] = []
        var result: [Song] = []
        for song in songs {
            let artists = Set(song.artist.split(whereSeparator: { ",&·".contains($0) }).map { plain(String($0)) }.filter { !$0.isEmpty })
            let millis = song.durationMillis
            let this = Seen(title: plain(song.title), artists: artists, seconds: millis > 0 ? millis / 1000 : nil)
            let twin = kept.contains { other in
                guard other.title == this.title else { return false }
                guard other.artists.isEmpty || this.artists.isEmpty || !other.artists.isDisjoint(with: this.artists) else { return false }
                guard let a = other.seconds, let b = this.seconds else { return true }
                return abs(a - b) <= 5
            }
            if twin { continue }
            kept.append(this)
            result.append(song)
        }
        return result
    }

    /// What the listener hasn't played yet (and, for an artist's radio, not that artist), shuffled;
    /// unfiltered when too little is left for a station.
    static func discovered(_ candidates: [Song], heard: [Song], artist: String?) -> [Song] {
        let played = Set(heard.map(\.videoId))
        let name = artist?.lowercased()
        let fresh = candidates.filter { song in
            !played.contains(song.videoId) && (name == nil || !song.artist.lowercased().contains(name!))
        }
        return (fresh.count >= 12 ? fresh : candidates).shuffled()
    }

    /// Three of the mood's own playlists, shuffled together, from the shelf nearest the listener.
    private static func moodSongs(_ mood: TopPickMood, from repository: YTMusicRepository) async -> [Song] {
        guard let shelves = try? await repository.moodGenreShelves(browseId: TopPickMood.categoryBrowseId,
                                                                  params: mood.params) else { return [] }
        func playlists(_ shelf: HomeShelf) -> [String] {
            shelf.items.compactMap(\.browseId).filter { $0.hasPrefix("VL") }
        }
        let hints = TopPickMood.regionHints(Locale.current.region?.identifier)
        func score(_ shelf: HomeShelf) -> Int {
            let title = shelf.title.lowercased()
            return 2 * mood.shelfWords.count { title.contains($0) } + hints.count { title.contains($0) }
        }
        let candidates = shelves.filter { !playlists($0).isEmpty }
        guard let best = candidates.map(score).max(),
              let shelf = candidates.filter({ score($0) == best }).randomElement() else { return [] }
        var songs: [Song] = []
        for id in playlists(shelf).prefix(6).shuffled().prefix(3) {
            songs += (try? await repository.browseSongs(browseId: id).songs) ?? []
        }
        var seen = Set<String>()
        return Array(songs.filter { seen.insert($0.videoId).inserted }.shuffled().prefix(stationSize))
    }
}

@MainActor
@Observable
final class TopPicksModel {
    private(set) var picks: [TopPick] = []
    /// The artist pages the picks were built from; Home's artist sections read them too.
    private(set) var artistPages: [ArtistPage] = []
    private var listener: String?

    /// Builds the row once per listener; `force` (pull to refresh) builds it again.
    func load(_ repository: YTMusicRepository, listener: String?, shelves: [HomeShelf], force: Bool = false) async {
        guard force || picks.isEmpty || self.listener != listener else { return }
        self.listener = listener
        let hour = Calendar.current.component(.hour, from: .now)
        let openers = TopPicks.openers(mood: TopPickMood.suiting(hour: hour).randomElement() ?? .feelGood)
        if !force || picks.isEmpty { picks = openers }

        let history = (try? await repository.history()) ?? []
        let heard = Set(history.compactMap(\.thumbnailUrl))
        let stationCovers = Array(NSOrderedSet(array: history.compactMap(\.thumbnailUrl)).array.compactMap { $0 as? String }.prefix(4))
        let fresh = Array(NSOrderedSet(array: shelves.flatMap(\.items).compactMap(\.thumbnailUrl).filter { !heard.contains($0) })
            .array.compactMap { $0 as? String }.prefix(4))
        var artists: [ArtistPage] = []
        for id in TopPicks.rankedArtists(history).prefix(14).shuffled().prefix(3) {
            if let page = try? await repository.artistLanding(browseId: id) { artists.append(page) }
        }
        var mixes = shelves.flatMap(\.items).filter(TopPicks.isMix)
        if mixes.isEmpty {
            mixes = ((try? await repository.shelfItems(browseId: "FEmusic_mixed_for_you")) ?? []).filter(TopPicks.isMix)
        }
        // Another listener may have signed in while these were loading.
        guard self.listener == listener else { return }
        // The cards after the two openers come in a different order each time the row is built.
        var extras = TopPicks.extras(artists: artists, mixes: mixes).shuffled()
        for index in extras.indices where extras[index].id == "discovery" { extras[index].covers = fresh }
        var withCovers = openers
        for index in withCovers.indices where withCovers[index].id == "station" { withCovers[index].covers = stationCovers }
        picks = withCovers + extras
    }
}

/// What the listener chose for the row's cards; by default it follows the Home layout.
enum TopPicksLook: String, CaseIterable, Identifiable {
    case auto, squares, tall, circles, wide
    /// The picks as Reel's full-width hero, swiped through.
    case reel
    /// No cards at all: only the heading stays, with this menu, so the row can be brought back.
    case hidden

    static let key = "appearance.topPicksLook"
    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: "Match Home layout"
        case .squares: "Squares"
        case .tall: "Tall cards"
        case .circles: "Circles"
        case .wide: "Wide cards"
        case .reel: "Reel (full screen)"
        case .hidden: "Hide Top Picks"
        }
    }

    var symbol: String {
        switch self {
        case .auto: "wand.and.stars"
        case .squares: "square.fill"
        case .tall: "rectangle.portrait.fill"
        case .circles: "circle.fill"
        case .wide: "rectangle.fill"
        case .reel: "rectangle.portrait.fill"
        case .hidden: "eye.slash"
        }
    }
}

/// How the row looks: its cards' size and shape, and where the caption sits.
struct TopPickForm: Equatable {
    /// The card's width; nil takes a share of the page.
    var width: CGFloat?
    /// Width over height.
    var ratio: CGFloat = 0.75
    var corner: CGFloat = 14
    var circle = false
    /// The caption under the picture (small cards) rather than on it.
    var captionBelow = false
    var spacing: CGFloat = 12

    func cardWidth(in page: CGFloat) -> CGFloat { width ?? min(page * 0.58, 260) }

    private static func below(_ width: CGFloat, _ corner: CGFloat, ratio: CGFloat = 1, spacing: CGFloat = 12) -> TopPickForm {
        TopPickForm(width: width, ratio: ratio, corner: corner, captionBelow: true, spacing: spacing)
    }

    private static func on(_ width: CGFloat, _ corner: CGFloat, ratio: CGFloat, spacing: CGFloat = 12) -> TopPickForm {
        TopPickForm(width: width, ratio: ratio, corner: corner, spacing: spacing)
    }

    static func form(for style: HomeStyle, look: TopPicksLook = .auto, page: CGFloat = 402) -> TopPickForm {
        switch look {
        case .squares: return below(150, 14)
        case .tall: return TopPickForm()
        case .circles: return TopPickForm(width: 136, ratio: 1, circle: true, captionBelow: true, spacing: 14)
        case .wide: return on(min(page - 80, 320), 18, ratio: 1.65)
        case .auto, .reel, .hidden: break
        }
        // Each layout's card, as in the Android app (topPickForm).
        return switch style {
        case .dailyFeed: below(164, 12, spacing: 14)
        case .editorialStudio: below(132, 2, ratio: 132.0 / 172)
        case .compactDaily: below(112, 8, spacing: 10)
        case .modularBento: on(156, 18, ratio: 1, spacing: 8)
        case .artistFirst: TopPickForm(width: 120, ratio: 1, circle: true, captionBelow: true, spacing: 16)
        case .coverflow: below(112, 10, spacing: 10)
        case .storyRings: on(150, 18, ratio: 150.0 / 220)
        case .spotlight: below(132, 14)
        case .prism: TopPickForm(width: nil, ratio: 0.75, corner: 20, spacing: 14)
        case .reel: below(132, 22, spacing: 14)
        case .matrixTerminal, .unixMinimal, .retroSystem, .monthlyPulse, .glassConsole, .softPress, .daylight,
             .dotWidgets, .brutalPoster: below(132, 14)
        case .polaroidWall: below(132, 2, spacing: 16)
        }
    }
}

/// The row. It sits above every Home layout and takes that layout's heading and card form.
struct TopPicksRow: View {
    let picks: [TopPick]
    let name: String?
    let width: CGFloat
    let style: HomeStyle
    /// The card whose queue is being fetched.
    let busy: String?
    let onTap: (TopPick, String) -> Void

    @AppStorage(TopPicksLook.key) private var look = TopPicksLook.auto

    private var form: TopPickForm { .form(for: style, look: look, page: width) }
    private var cardWidth: CGFloat { form.cardWidth(in: width) }
    private var cardHeight: CGFloat { cardWidth / form.ratio }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            StyledShelfHeader(style: style, shelf: HomeShelf(title: "Top Picks for You", items: []), index: 0)
                .overlay(alignment: .trailing) { lookMenu }
            if look == .hidden {
                EmptyView()
            } else if look == .reel {
                // The whole width, tall, swiped through: Reel's hero for these picks.
                ReelHero(entries: ReelEntry.pickEntries(picks, name: name, onTap: onTap), width: width, bleeds: false)
            } else {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: form.spacing) {
                    ForEach(picks) { pick in
                        let title = pick.title.isEmpty ? TopPicks.stationTitle(name) : pick.title
                        Button { onTap(pick, title) } label: { card(pick, title: title) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
            .scrollClipDisabled()
            .modifier(PrismEdgeBlur(on: style == .prism))
            }
        }
        .padding(.bottom, look == .hidden ? 8 : BrowseMetrics.shelfBottom)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.topPicks")
    }

    private var lookMenu: some View {
        Menu {
            Picker("Top Picks layout", selection: $look) {
                ForEach(TopPicksLook.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
            }
            if !HiddenPicks.shared.ids.isEmpty {
                Button("Show hidden recommendations", systemImage: "arrow.uturn.backward") {
                    HiddenPicks.shared.restoreAll()
                }
            }
        } label: {
            Image(systemName: "square.grid.2x2")
                .font(.body.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .padding(.trailing, BrowseMetrics.gutter - 10)
        .accessibilityLabel("Top Picks layout")
        .accessibilityIdentifier("home.topPicks.layout")
    }

    private func clip<V: View>(_ view: V) -> some View {
        Group {
            if form.circle {
                view.clipShape(Circle()).contentShape(Circle())
            } else {
                view.clipShape(RoundedRectangle(cornerRadius: form.corner, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: form.corner, style: .continuous))
            }
        }
    }

    @ViewBuilder
    private func card(_ pick: TopPick, title: String) -> some View {
        if style == .prism {
            PrismPickCard(pick: pick, title: title, width: cardWidth, busy: busy == pick.id)
        } else {
        let picture = clip(
            art(pick)
                .frame(width: cardWidth, height: cardHeight)
                .overlay { if busy == pick.id { ProgressView().controlSize(.large).tint(.white) } }
        )
        if form.captionBelow {
            VStack(alignment: form.circle ? .center : .leading, spacing: 6) {
                picture
                VStack(alignment: form.circle ? .center : .leading, spacing: 1) {
                    Text(pick.eyebrow).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1)
                    Text(title).font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(1)
                }
                .multilineTextAlignment(form.circle ? .center : .leading)
            }
            .frame(width: cardWidth)
        } else {
            picture.overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(pick.eyebrow).font(.inter(12, .medium, relativeTo: .caption)).opacity(0.85).lineLimit(1)
                    Text(title).font(.inter(17, .medium, relativeTo: .body)).lineLimit(2)
                }
                .foregroundStyle(.white)
                .padding(14)
                .padding(.top, 36)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom))
            }
        }
        }
    }

    /// Home draws no Motion Objects: they cost scrolling smoothness for little.
    private func cardObject(_ pick: TopPick) -> some View {
        EmptyView()
    }

    /// Generated cards are the Prism layout's own fluid blobs, each in its own colours (Station
    /// pink, Discovery purple, a mood in its own pair), kept still so the row scrolls cheaply.
    /// Cards with real cover art keep their picture.
    @ViewBuilder
    private func art(_ pick: TopPick) -> some View {
        switch pick.kind {
        case .replay:
            RewrapCardArt(covers: pick.covers, width: cardWidth)
        case .station:
            CoverCollage(covers: pick.covers, fallback: PrismFluid(title: "Supermix", animated: false))
        case .discovery:
            CoverCollage(covers: pick.covers, fallback: PrismFluid(title: "Discover Mix", animated: false))
        case .mood(let mood):
            MoodGlassCard(mood: mood, key: pick.title, width: cardWidth)
        default:
            // The picture fills a tall card, so it is fetched at the card's height.
            ArtworkImage(pick.image, pixels: 720, cornerRadius: 0)
        }
    }
}

/// A mood as a still Prism blob in its own colours with a frosted glass panel along the bottom
/// holding its symbol and name.
private struct MoodGlassCard: View {
    let mood: TopPickMood
    let key: String
    let width: CGFloat

    var body: some View {
        ZStack(alignment: .bottom) {
            PrismFluid(pair: mood.colors, key: key, animated: false)
            HStack(spacing: 10) {
                Image(systemName: mood.symbol)
                    .font(.system(size: width * 0.11, weight: .semibold))
                    .frame(width: width * 0.18, height: width * 0.18)
                    .background(.white.opacity(0.22), in: Circle())
                Text(mood.title)
                    .font(.system(size: width * 0.095, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(width * 0.05)
            .background(.ultraThinMaterial.opacity(0.9), in: RoundedRectangle(cornerRadius: width * 0.09, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: width * 0.09, style: .continuous).strokeBorder(.white.opacity(0.3), lineWidth: 0.75))
            .padding(width * 0.05)
        }
    }
}

/// The yearly rewrap as a card: the year's last two digits huge and faint on a warm brown fade, with the
/// year's top covers fanned in from the right edge (the same picture as Reel's rewrap poster).
struct RewrapCardArt: View {
    let covers: [String]
    let width: CGFloat

    var body: some View {
        let digits = String(String(Calendar.current.component(.year, from: Date())).suffix(2))
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(red: 0.55, green: 0.38, blue: 0.24), Color(red: 0.16, green: 0.12, blue: 0.1), .black],
                           startPoint: .top, endPoint: .bottom)
            Text(digits)
                .font(.system(size: width * 0.9, weight: .bold))
                .tracking(-width * 0.03)
                .foregroundStyle(.white.opacity(0.28))
                .minimumScaleFactor(0.5).lineLimit(1)
                .offset(x: -width * 0.04, y: -width * 0.05)
            ForEach(Array(covers.prefix(3).enumerated().reversed()), id: \.offset) { k, url in
                let step = CGFloat(2 - k)
                ArtworkImage(url, pixels: 360, cornerRadius: width * 0.07)
                    .frame(width: width * 0.55, height: width * 0.55)
                    .shadow(color: .black.opacity(0.35), radius: 10, y: 5)
                    .offset(x: width * (0.78 - 0.16 * step), y: width * (0.25 + 0.2 * step))
            }
            LinearGradient(colors: [.clear, .black.opacity(0.5)], startPoint: .center, endPoint: .bottom)
        }
        .clipped()
    }
}

/// A 2×2 mosaic of real covers under a soft dark fade, so the card reads as a playlist. With fewer
/// than four covers (not loaded yet, or no history) the Prism blob stands in.
private struct CoverCollage<Fallback: View>: View {
    let covers: [String]
    let fallback: Fallback

    var body: some View {
        if covers.count < 4 {
            fallback
        } else {
            GeometryReader { proxy in
                let half = proxy.size.width / 2
                VStack(spacing: 0) {
                    HStack(spacing: 0) { tile(0, half); tile(1, half) }
                    HStack(spacing: 0) { tile(2, half); tile(3, half) }
                }
                .overlay(LinearGradient(stops: [.init(color: .clear, location: 0.45), .init(color: .black.opacity(0.55), location: 1)],
                                        startPoint: .top, endPoint: .bottom))
            }
        }
    }

    private func tile(_ index: Int, _ side: CGFloat) -> some View {
        ArtworkImage(covers[index], pixels: 360, cornerRadius: 0)
            .frame(width: side, height: side)
            .clipped()
    }
}

/// The station card's artwork, as on Android: a coral-to-pink field with a bold chevron
/// pointing right and two more trailing it. A still picture: redrawn thirty times a second, with
/// the bars blurring what is behind them, it cost frames for a shimmer.
private struct StationArt: View {
    var body: some View {
        Canvas { context, size in
            func chevron(tipX: CGFloat, depth: CGFloat, spread: CGFloat) -> Path {
                var path = Path()
                let midY = size.height * 0.5
                path.move(to: CGPoint(x: tipX, y: midY))
                path.addLine(to: CGPoint(x: tipX - depth, y: midY - spread))
                path.addLine(to: CGPoint(x: tipX - depth * 0.55, y: midY))
                path.addLine(to: CGPoint(x: tipX - depth, y: midY + spread))
                path.closeSubpath()
                return path
            }
            context.fill(chevron(tipX: size.width * 0.98, depth: size.width * 0.72, spread: size.height * 0.5),
                         with: .color(Color(red: 1.0, green: 0.42, blue: 0.62).opacity(0.85)))
            context.fill(chevron(tipX: size.width * 0.74, depth: size.width * 0.5, spread: size.height * 0.36),
                         with: .color(Color(red: 1.0, green: 0.55, blue: 0.3).opacity(0.75)))
            context.fill(chevron(tipX: size.width * 0.52, depth: size.width * 0.34, spread: size.height * 0.24),
                         with: .color(.white.opacity(0.14)))
        }
        .background(LinearGradient(colors: [Color(red: 1.0, green: 0.55, blue: 0.2), Color(red: 0.93, green: 0.12, blue: 0.3)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        // A soft light across the card.
        .overlay {
            LinearGradient(colors: [.clear, .white.opacity(0.18), .clear],
                           startPoint: UnitPoint(x: 0.2, y: 0), endPoint: UnitPoint(x: 0.8, y: 1))
        }
        .accessibilityHidden(true)
    }
}

/// The Discovery Station's artwork: a fan of coloured shards opening from the right edge.
private struct DiscoveryArt: View {
    var body: some View {
        Canvas { context, size in
            let apex = CGPoint(x: size.width, y: size.height * 0.46)
            let colors: [Color] = [.indigo, .blue, .teal, .purple, .indigo, .blue]
            let shards = 12
            for index in 0..<shards {
                let top = CGFloat(index) / CGFloat(shards)
                let bottom = CGFloat(index + 1) / CGFloat(shards)
                var shard = Path()
                shard.move(to: apex)
                shard.addLine(to: CGPoint(x: -size.width * 0.1, y: size.height * (top * 1.3 - 0.15)))
                shard.addLine(to: CGPoint(x: -size.width * 0.1, y: size.height * (bottom * 1.3 - 0.15)))
                shard.closeSubpath()
                context.fill(shard, with: .color(colors[index % colors.count].opacity(0.35 + 0.4 * Double(index % 3) / 2)))
            }
        }
        .background(LinearGradient(colors: [.purple, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
        .accessibilityHidden(true)
    }
}

import BitChordCore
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
        case mood(TopPickMood)
        /// Opens the album or single.
        case latestRelease(browseId: String)
        /// The radio off the artist's top song.
        case artistAndSimilar(seed: String)
        /// The artist's own songs, shuffled.
        case featuredArtist(songsBrowseId: String?, songs: [Song])
        case mix(browseId: String, shuffled: Bool)
    }

    let id: String
    let kind: Kind
    let eyebrow: String
    /// Empty for the station, which the row names after the listener.
    var title = ""
    var image: String?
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
        for (word, shuffled) in [("new release", false), ("discover", true), ("supermix", true)] {
            guard let mix = mixes.first(where: { $0.title.lowercased().contains(word) }), let id = mix.browseId else { continue }
            cards.append(TopPick(id: "mix-\(word)", kind: .mix(browseId: id, shuffled: shuffled),
                                 eyebrow: "Made for You", title: mix.title, image: mix.thumbnailUrl))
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
            return await moodSongs(mood, from: repository)
        case .latestRelease:
            return []
        case .artistAndSimilar(let seed):
            return (try? await repository.radio(videoId: seed)) ?? []
        case .featuredArtist(let browseId, let songs):
            if let browseId, let all = try? await repository.browseSongs(browseId: browseId).songs, !all.isEmpty {
                return all.shuffled()
            }
            return songs.shuffled()
        case .mix(let browseId, let shuffled):
            let songs = (try? await repository.browseSongs(browseId: browseId).songs) ?? []
            return shuffled ? songs.shuffled() : songs
        }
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
    private var listener: String?

    /// Builds the row once per listener; `force` (pull to refresh) builds it again.
    func load(_ repository: YTMusicRepository, listener: String?, shelves: [HomeShelf], force: Bool = false) async {
        guard force || picks.isEmpty || self.listener != listener else { return }
        self.listener = listener
        let hour = Calendar.current.component(.hour, from: .now)
        let openers = TopPicks.openers(mood: TopPickMood.suiting(hour: hour).randomElement() ?? .feelGood)
        if !force || picks.isEmpty { picks = openers }

        let history = (try? await repository.history()) ?? []
        var artists: [ArtistPage] = []
        for id in TopPicks.rankedArtists(history).prefix(6).shuffled().prefix(3) {
            if let page = try? await repository.artistLanding(browseId: id) { artists.append(page) }
        }
        var mixes = shelves.flatMap(\.items).filter(TopPicks.isMix)
        if mixes.isEmpty {
            mixes = ((try? await repository.shelfItems(browseId: "FEmusic_mixed_for_you")) ?? []).filter(TopPicks.isMix)
        }
        // Another listener may have signed in while these were loading.
        guard self.listener == listener else { return }
        picks = openers + TopPicks.extras(artists: artists, mixes: mixes)
    }
}

/// The row: tall cards, the next one showing past the edge. It sits above every Home layout.
struct TopPicksRow: View {
    let picks: [TopPick]
    let name: String?
    let width: CGFloat
    /// The card whose queue is being fetched.
    let busy: String?
    let onTap: (TopPick, String) -> Void

    private var cardWidth: CGFloat { min(width * 0.54, 240) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Top Picks for You")
                .font(.title2.bold())
                .padding(.horizontal, BrowseMetrics.gutter)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(picks) { pick in
                        let title = pick.title.isEmpty ? TopPicks.stationTitle(name) : pick.title
                        Button { onTap(pick, title) } label: { card(pick, title: title) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
            .frame(height: cardWidth / 0.75)
        }
        .padding(.top, 8)
        .padding(.bottom, 16)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.topPicks")
    }

    private func card(_ pick: TopPick, title: String) -> some View {
        art(pick)
            .frame(width: cardWidth, height: cardWidth / 0.75)
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(pick.eyebrow).font(.caption.weight(.semibold)).opacity(0.85).lineLimit(1)
                    Text(title).font(.headline).lineLimit(2)
                }
                .foregroundStyle(.white)
                .padding(14)
                .padding(.top, 36)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom))
            }
            .overlay {
                if busy == pick.id { ProgressView().controlSize(.large).tint(.white) }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private func art(_ pick: TopPick) -> some View {
        switch pick.kind {
        case .station:
            StationArt()
        case .mood(let mood):
            ZStack {
                LinearGradient(colors: mood.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: mood.symbol)
                    .font(.system(size: cardWidth * 0.34, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
        default:
            // The picture fills a tall card, so it is fetched at the card's height.
            ArtworkImage(pick.image, pixels: 720, cornerRadius: 0)
        }
    }
}

/// The station card's artwork: rings around a radio mark, in the listener's accent colour.
private struct StationArt: View {
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                Color.black
                LinearGradient(colors: [theme.accentColor, theme.accentColor.opacity(0.45)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                ForEach(1..<4) { ring in
                    Circle().strokeBorder(.white.opacity(0.16), lineWidth: 1)
                        .frame(width: side * (0.34 + 0.24 * CGFloat(ring)))
                }
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: max(side * 0.28, 12), weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .accessibilityHidden(true)
    }
}

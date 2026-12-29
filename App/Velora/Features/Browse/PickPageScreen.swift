import VeloraCore
import PlaybackQueue
import SwiftUI

/// Songs a featured-artist pick already holds, for its page.
enum PickPageSongs { nonisolated(unsafe) static var table: [String: [Song]] = [:] }

/// What a Top Pick page is made from. Hashable so it can ride in an ``AppRoute``.
struct PickPageSeed: Hashable {
    /// "station", "mood:<case name>", "radio:<videoId>" or "discovery:<videoId>|<artist>".
    var token: String
    var title: String
    var eyebrow: String

    init?(_ pick: TopPick, title: String) {
        switch pick.kind {
        case .station:
            token = "station"
        case .mood(let mood):
            token = "mood:\(mood)"
        case .artistAndSimilar(let seed):
            token = "radio:\(seed)"
        case .featuredArtist(let browseId, let songs):
            // The songs ride in a side table: a route has to stay small and Hashable.
            PickPageSongs.table[pick.id] = songs
            token = "artist:\(pick.id)|\(browseId ?? "")"
        case .discovery(nil, let seed, let artist):
            token = "discovery:\(seed ?? "")|\(artist ?? "")"
        default:
            return nil
        }
        self.title = title
        eyebrow = pick.eyebrow
    }

    var pick: TopPick? {
        if token == "station" { return TopPick(id: "station", kind: .station, eyebrow: eyebrow, title: title) }
        if token.hasPrefix("mood:") {
            let name = String(token.dropFirst(5))
            guard let mood = TopPickMood.allCases.first(where: { "\($0)" == name }) else { return nil }
            return TopPick(id: "mood", kind: .mood(mood), eyebrow: eyebrow, title: title)
        }
        if token.hasPrefix("radio:") {
            return TopPick(id: token, kind: .artistAndSimilar(seed: String(token.dropFirst(6))), eyebrow: eyebrow, title: title)
        }
        if token.hasPrefix("artist:") {
            let parts = token.dropFirst(7).split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            let id = parts.first ?? ""
            let browseId = parts.count > 1 && !parts[1].isEmpty ? parts[1] : nil
            return TopPick(id: id, kind: .featuredArtist(songsBrowseId: browseId, songs: PickPageSongs.table[id] ?? []),
                           eyebrow: eyebrow, title: title)
        }
        if token.hasPrefix("discovery:") {
            let parts = token.dropFirst(10).split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            let seed = parts.first.flatMap { $0.isEmpty ? nil : $0 }
            let artist = parts.count > 1 && !parts[1].isEmpty ? parts[1] : nil
            return TopPick(id: token, kind: .discovery(browseId: nil, seed: seed, artist: artist), eyebrow: eyebrow, title: title)
        }
        return nil
    }
}

/// A station or mood opened as a page, as Prism does: its glowing blob over the title, Play and
/// Shuffle, then the tracks it would play.
struct PickPageScreen: View {
    let seed: PickPageSeed

    @Environment(AppModel.self) private var app
    @Environment(PlayerController.self) private var player
    @State private var songs: [Song] = []
    @State private var loaded = false

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                header
                if !loaded {
                    ListSkeleton(rows: 8).padding(.top, 16)
                } else if songs.isEmpty {
                    Text("Nothing here yet.").foregroundStyle(.secondary).padding(.top, 40)
                } else {
                    ForEach(Array(songs.enumerated()), id: \.offset) { index, song in
                        SongRow(song: song) { start(at: index, asksFirst: true) }
                    }
                }
            }
        }
        .task(id: seed) { await load() }
    }

    private var header: some View {
        VStack(spacing: 14) {
            ZStack {
                PrismFluid(title: seed.title)
                Text(seed.title)
                    .font(.inter(30, .semibold, relativeTo: .body))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.25), radius: 8)
                    .padding(.horizontal, 24)
            }
            .frame(width: 250, height: 250)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.top, 12)
            Text(seed.title).font(.inter(22, .semibold, relativeTo: .title2))
            Text(loaded ? "\(seed.eyebrow) · \(songs.count) tracks" : seed.eyebrow)
                .font(.inter(15, .regular, relativeTo: .subheadline)).foregroundStyle(.secondary)
            HStack(spacing: 16) {
                Button { start(at: 0, shuffled: true) } label: {
                    Image(systemName: "shuffle").font(.system(size: 18, weight: .semibold))
                        .frame(width: 52, height: 52).background(.thinMaterial, in: Circle())
                }
                Button { start(at: 0) } label: {
                    Label("Play", systemImage: "play.fill").font(.inter(17, .medium, relativeTo: .body))
                        .frame(width: 150, height: 52).background(Color.primary, in: Capsule())
                        .foregroundStyle(Color(.systemBackground))
                }
            }
            .buttonStyle(.plain)
            .disabled(songs.isEmpty)
            .padding(.bottom, 12)
        }
    }

    private func load() async {
        guard let pick = seed.pick else { loaded = true; return }
        let result = await TopPicks.queue(pick, from: app.repository)
        songs = result
        loaded = true
    }

    private func start(at index: Int, shuffled: Bool = false, asksFirst: Bool = false) {
        guard !songs.isEmpty else { return }
        let queue = shuffled ? songs.shuffled() : songs
        if asksFirst {
            player.tapPlay(queue, startAt: index, source: QueueSource(title: seed.title, type: .home))
            return
        }
        _ = player.play(queue, startAt: shuffled ? 0 : index, source: QueueSource(title: seed.title, type: .home))
    }
}

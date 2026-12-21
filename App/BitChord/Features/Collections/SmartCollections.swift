import BitChordCore
import PlaybackQueue
import Replay
import SwiftUI

// Smart Collections, restored from the original VELORA Library: playlists the app derives from
// what this device recorded (the Replay buckets) and nothing else. A collection with nothing that
// qualifies is left out rather than padded. VELORA's "After Midnight" is not here: Replay keeps the
// hours of the day only in total, not per track, so it cannot be built honestly.

nonisolated enum SmartCollection: String, CaseIterable, Identifiable, Hashable, Sendable {
    case onRepeat, topSongs, forgotten

    var id: String { rawValue }

    var title: String {
        switch self {
        case .onRepeat: "On Repeat"
        case .topSongs: "Your Top Songs"
        case .forgotten: "Forgotten Favourites"
        }
    }

    var rule: String {
        switch self {
        case .onRepeat: "Played 3+ times this month or last"
        case .topSongs: "Your most-listened songs on this iPhone"
        case .forgotten: "Played 3+ times, but not in the last 30 days"
        }
    }

    var symbol: String {
        switch self {
        case .onRepeat: "repeat"
        case .topSongs: "chart.bar.fill"
        case .forgotten: "clock.arrow.circlepath"
        }
    }

    static let limit = 25

    /// Each collection's songs, from Replay's monthly buckets. Pure.
    static func build(buckets: [ReplayStoredBucket], now: Date = .now, calendar: Calendar = .current) -> [SmartCollection: [Song]] {
        struct Merged { var entry: ReplayTrackEntry; var recentPlays = 0 }
        let today = calendar.dateComponents([.year, .month], from: now)
        let thisMonth = ReplayMonth(year: today.year ?? 1970, month: today.month ?? 1)
        let recentKeys: Set<String> = [thisMonth.key, thisMonth.advanced(by: -1).key]
        var tracks: [String: Merged] = [:]
        for bucket in buckets {
            let recent = recentKeys.contains(bucket.month)
            for entry in bucket.tracks {
                var merged = tracks[entry.id] ?? Merged(entry: ReplayTrackEntry(id: entry.id))
                if entry.last >= merged.entry.last {
                    // The newest month's details win (title, art), as they are the freshest.
                    let (ms, plays, last) = (merged.entry.ms, merged.entry.plays, merged.entry.last)
                    merged.entry = entry
                    merged.entry.ms = ms
                    merged.entry.plays = plays
                    merged.entry.last = max(last, entry.last)
                }
                merged.entry.ms += entry.ms
                merged.entry.plays += entry.plays
                if recent { merged.recentPlays += entry.plays }
                tracks[entry.id] = merged
            }
        }
        let all = Array(tracks.values)
        let monthAgo = Int64((now.timeIntervalSince1970 - 30 * 86_400) * 1000)
        func songs(_ list: [Merged]) -> [Song] {
            list.prefix(limit).map { m in
                Song(videoId: m.entry.id, title: m.entry.title, artist: m.entry.artist, thumbnailUrl: m.entry.art,
                     artistId: m.entry.artistId, albumId: m.entry.albumId, albumName: m.entry.album)
            }
        }
        var result: [SmartCollection: [Song]] = [:]
        let onRepeat = all.filter { $0.recentPlays >= 3 }
            .sorted { $0.recentPlays != $1.recentPlays ? $0.recentPlays > $1.recentPlays : $0.entry.id < $1.entry.id }
        let top = all.filter { $0.entry.ms > 0 }
            .sorted { $0.entry.ms != $1.entry.ms ? $0.entry.ms > $1.entry.ms : $0.entry.id < $1.entry.id }
        let forgotten = all.filter { $0.entry.plays >= 3 && $0.entry.last < monthAgo }
            .sorted { $0.entry.plays != $1.entry.plays ? $0.entry.plays > $1.entry.plays : $0.entry.id < $1.entry.id }
        if !onRepeat.isEmpty { result[.onRepeat] = songs(onRepeat) }
        if !top.isEmpty { result[.topSongs] = songs(top) }
        if !forgotten.isEmpty { result[.forgotten] = songs(forgotten) }
        return result
    }
}

/// Loads the collections off the main thread from the Replay recorder.
@MainActor
@Observable
final class SmartCollectionsModel {
    private(set) var collections: [SmartCollection: [Song]] = [:]

    func load(stats: ReplayListeningStats) async {
        collections = await Task.detached(priority: .utility) {
            SmartCollection.build(buckets: stats.exportAll())
        }.value
    }
}

/// The Smart Collections shelf in the Library, as in VELORA: a card per collection with its rule.
struct SmartCollectionsShelf: View {
    @Environment(AppModel.self) private var model
    @State private var smart = SmartCollectionsModel()

    var body: some View {
        let present: [SmartCollection] = SmartCollection.allCases.filter { smart.collections[$0] != nil }
        // A stack, not a Group: the task must run while the shelf is still empty.
        VStack(spacing: 0) {
            if !present.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Smart Collections").font(.inter(20, .semibold, relativeTo: .title3))
                        Text("Built from your plays on this iPhone").font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, Space.inset)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(present) { collection in
                                Button { model.router.open(.smartCollection(collection.rawValue)) } label: {
                                    SmartCollectionCard(collection: collection, songs: smart.collections[collection] ?? [])
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("smart.\(collection.rawValue)")
                            }
                        }
                        .padding(.horizontal, Space.inset)
                    }
                }
                .padding(.vertical, 12)
            }
        }
        .task { await smart.load(stats: model.replayStats) }
    }
}

private struct SmartCollectionCard: View {
    let collection: SmartCollection
    let songs: [Song]
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let covers = Array(songs.compactMap(\.thumbnailUrl).prefix(3))
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Image(systemName: collection.symbol).font(.title3).foregroundStyle(theme.accentColor)
                Spacer()
                HStack(spacing: -14) {
                    ForEach(Array(covers.enumerated()), id: \.offset) { _, url in
                        ArtworkImage(url, pixels: ArtworkSize.row, cornerRadius: 6)
                            .frame(width: 34, height: 34)
                            .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
                    }
                }
                .accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            Text(collection.title).font(.inter(17, .medium, relativeTo: .body)).foregroundStyle(.primary)
            Text(collection.rule).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
        }
        .padding(14)
        .frame(width: 176, height: 150, alignment: .leading)
        .themedCard(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// One Smart Collection as a list; tapping a song plays the collection from there.
struct SmartCollectionScreen: View {
    let collection: SmartCollection
    @Environment(AppModel.self) private var model
    @Environment(PlayerController.self) private var player
    @State private var smart = SmartCollectionsModel()

    var body: some View {
        let songs = smart.collections[collection] ?? []
        List {
            Section {
                ForEach(Array(songs.enumerated()), id: \.element.videoId) { index, song in
                    Button {
                        _ = player.play(songs, startAt: index, source: QueueSource(title: collection.title, type: .replay))
                    } label: {
                        HStack(spacing: 12) {
                            ArtworkImage(song.thumbnailUrl, pixels: ArtworkSize.row, cornerRadius: 6).frame(width: 46, height: 46)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(song.title).font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(1)
                                Text(song.artist).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            } footer: {
                Text("\(collection.rule). Recorded on this device only.")
            }
        }
        .navigationTitle(collection.title)
        .themedCanvas()
        .task { await smart.load(stats: model.replayStats) }
        .accessibilityIdentifier("screen.smartCollection")
    }
}

import BitChordCore
import InnerTube
import Replay
import SwiftUI

/// What the account's YouTube Music history can say about recent listening. It survives a
/// reinstall, but it lists plays without how long each lasted, so the time is every listed song
/// played in full: an estimate, and labelled as one.
struct HistoryStats: Equatable {
    struct Ranked: Equatable, Identifiable {
        var name: String
        var count: Int
        var art: String?
        var id: String { name.lowercased() }
    }

    struct Day: Equatable, Identifiable {
        var title: String
        var count: Int
        var id: String { title }
    }

    var songs = 0
    var estimatedMinutes = 0
    var artists: [Ranked] = []
    var albums: [Ranked] = []
    var days: [Day] = []

    var isEmpty: Bool { songs == 0 }

    init(days history: [InnerTubeParser.HistoryDay]) {
        let rows = history.flatMap(\.songs)
        songs = Set(rows.map(\.videoId)).count
        estimatedMinutes = rows.reduce(0) { $0 + $1.durationMillis } / 60_000
        artists = Self.ranked(rows.compactMap { song in
            replayLeadArtist(of: song.artist).map { ($0, song.videoId, song.thumbnailUrl) }
        })
        albums = Self.ranked(rows.compactMap { song in
            guard let album = song.albumName, !album.isEmpty else { return nil }
            return (album, song.videoId, song.thumbnailUrl)
        })
        days = history.map { Day(title: $0.title, count: $0.songs.count) }
    }

    /// Most different songs first, then most often listed; a tie keeps the one heard more
    /// recently ahead.
    private static func ranked(_ rows: [(name: String, videoId: String, art: String?)]) -> [Ranked] {
        var order: [String] = []
        var found: [String: (name: String, art: String?, songs: Set<String>, listed: Int)] = [:]
        for row in rows {
            let key = row.name.lowercased()
            if found[key] == nil {
                found[key] = (row.name, row.art, [], 0)
                order.append(key)
            }
            found[key]?.songs.insert(row.videoId)
            found[key]?.listed += 1
        }
        return order.enumerated()
            .sorted { first, second in
                let a = found[first.element]!, b = found[second.element]!
                return (a.songs.count, a.listed, second.offset) > (b.songs.count, b.listed, first.offset)
            }
            .prefix(5)
            .map { entry in
                let item = found[entry.element]!
                return Ranked(name: item.name, count: item.songs.count, art: item.art)
            }
    }
}

struct HistoryStatsBlock: View {
    let stats: HistoryStats
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("From your YouTube Music history").font(.inter(20, .semibold, relativeTo: .title3)).accessibilityAddTraits(.isHeader)
                Text("Your recent listening, on any device").font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("About \(stats.estimatedMinutes.formatted()) minutes")
                    .displayFont(32, weight: .medium)
                    .monospacedDigit()
                Text("\(stats.songs.formatted()) \(stats.songs == 1 ? "song" : "songs")")
                    .font(.inter(16, .regular, relativeTo: .callout))
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            list("Top artists", stats.artists, round: true)
            list("Top albums", stats.albums, round: false)
            if !stats.days.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("When").font(.inter(17, .medium, relativeTo: .body))
                    ForEach(stats.days) { day in
                        HStack {
                            Text(day.title)
                            Spacer()
                            Text("\(day.count) \(day.count == 1 ? "song" : "songs")")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        .font(.inter(15, .regular, relativeTo: .subheadline))
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themedCard()
        .padding(.horizontal, Space.inset)
        .accessibilityIdentifier("profile.history")
    }

    @ViewBuilder
    private func list(_ title: String, _ entries: [HistoryStats.Ranked], round: Bool) -> some View {
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.inter(17, .medium, relativeTo: .body))
                ForEach(entries) { entry in
                    HStack(spacing: 12) {
                        ArtworkImage(entry.art, pixels: ArtworkSize.row, cornerRadius: round ? 22 : 8)
                            .frame(width: 44, height: 44)
                        Text(entry.name).lineLimit(1)
                        Spacer(minLength: 8)
                        Text("\(entry.count) \(entry.count == 1 ? "song" : "songs")")
                            .font(.inter(15, .regular, relativeTo: .subheadline))
                            .foregroundStyle(accent)
                            .monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

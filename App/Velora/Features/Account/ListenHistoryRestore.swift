import Foundation
import Integrations
import Replay
import VeloraCore

/// Rebuilds Replay from what Last.fm or ListenBrainz kept, after a reinstall.
///
/// Only listens older than anything already on this device are added, so running it twice, or
/// after a few days of new listening, never counts a play twice.
@MainActor
struct ListenHistoryRestore {
    let stats: ReplayListeningStats

    /// Tracks without a known length count as a typical song, since Last.fm doesn't send one.
    static let assumedDurationMs: Int64 = 210_000

    struct Result { var added: Int; var months: Int }

    /// The first moment this device has listening for (now when it has none).
    func cutoff(now: Date = Date()) -> Int64 {
        var oldest = Int64(now.timeIntervalSince1970)
        for bucket in stats.exportAll() {
            for track in bucket.tracks where track.last > 0 { oldest = min(oldest, track.last / 1000) }
        }
        return oldest
    }

    func apply(_ listens: [PastListen], before: Int64) -> Result {
        var months = Set<String>()
        var added = 0
        for listen in listens where listen.listenedAt < before {
            let song = Song(videoId: Self.id(artist: listen.artist, title: listen.title),
                            title: listen.title, artist: listen.artist, albumName: listen.album)
            let date = Date(timeIntervalSince1970: TimeInterval(listen.listenedAt))
            stats.record(song, playedMs: listen.durationMs ?? Self.assumedDurationMs, countsAsPlay: true, at: date)
            months.insert(String(Calendar.current.component(.year, from: date) * 100 + Calendar.current.component(.month, from: date)))
            added += 1
        }
        stats.flush()
        return Result(added: added, months: months.count)
    }

    /// Stable per artist and title, so the same song lands on one row however often it was played.
    static func id(artist: String, title: String) -> String {
        var hash: UInt64 = 1_469_598_103_934_665_603
        for byte in "\(artist.lowercased())|\(title.lowercased())".utf8 { hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211 }
        return "past-" + String(hash, radix: 16)
    }
}

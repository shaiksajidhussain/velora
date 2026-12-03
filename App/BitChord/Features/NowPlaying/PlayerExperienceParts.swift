import BitChordCore
import PlaybackPolicy
import SwiftUI

// What fills the rest of the artwork's slot in the layouts that draw the cover smaller than the
// slot, or over the banner: Typography First's large type, Hi-Fi Studio's panel, Full Bleed's title.
// All of it is still apart from the studio clock, which ticks once a second while the song plays.
// The panel shows only what the player measured on this item; nothing here analyses the audio.

/// Drawn over the sleeve's slot (the card's place in the layout), above the banner.
struct PlayerSlotFill: View {
    let style: PlayerStyle
    let song: Song
    /// The slot's side.
    let side: CGFloat

    var body: some View {
        switch style {
        case .typographyFirst:
            TypographyFill(song: song, side: side)
        case .hiFiStudio:
            StudioPanel(side: side)
        case _ where style.titleOverArtwork:
            FullBleedTitle(song: song)
        default:
            EmptyView()
        }
    }
}

/// Typography First: the cover sits small top-left; the title, set large, fills the slot under it.
/// The credits row below keeps every action, so this type is decoration for VoiceOver.
private struct TypographyFill: View {
    let song: Song
    let side: CGFloat

    var body: some View {
        let cover = side * PlayerStyle.typographyFirst.sleeveScale
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 6) {
                Text("NOW PLAYING")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.55))
                Rectangle().fill(.white.opacity(0.35)).frame(width: 28, height: 1)
            }
            .padding(.leading, cover + 16)
            .padding(.top, 4)
            VStack(alignment: .leading, spacing: 8) {
                Text(song.title)
                    .font(.system(size: 44, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                    .lineLimit(3)
                    .minimumScaleFactor(0.5)
                Text(song.artist)
                    .font(.system(size: 20, weight: .regular, design: .serif).italic())
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .padding(.top, cover + 14)
        }
        .frame(width: side, height: side)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Full Bleed: the title large at the banner's foot.
private struct FullBleedTitle: View {
    let song: Song

    var body: some View {
        Text(song.title)
            .font(.system(size: 38, weight: .heavy))
            .foregroundStyle(.white)
            .lineLimit(2)
            .minimumScaleFactor(0.6)
            .shadow(color: .black.opacity(0.55), radius: 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .padding(.bottom, 10)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Hi-Fi Studio: a large monospaced clock and the measured stream, under the cover.
private struct StudioPanel: View {
    let side: CGFloat

    @Environment(PlayerController.self) private var player

    var body: some View {
        let cover = side * PlayerStyle.hiFiStudio.sleeveScale
        VStack(alignment: .leading, spacing: 10) {
            Spacer(minLength: 0)
            clock
            Rectangle().fill(.white.opacity(0.14)).frame(height: 1)
            specs
        }
        .frame(width: side, height: side - cover - 10, alignment: .bottom)
        .frame(width: side, height: side, alignment: .bottom)
        .allowsHitTesting(false)
    }

    @ViewBuilder private var clock: some View {
        // Ticks once a second while playing; still when paused.
        if player.isPlaying {
            TimelineView(.periodic(from: .now, by: 1)) { _ in clockText }
        } else {
            clockText
        }
    }

    private var clockText: some View {
        let elapsed = PlayerTime.format(player.position)
        let total = PlayerTime.format(player.duration)
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(elapsed)
                .font(.system(size: 40, weight: .light, design: .monospaced))
                .foregroundStyle(.white)
            Text("/ \(total)")
                .font(.system(size: 15, weight: .regular, design: .monospaced))
                .foregroundStyle(.white.opacity(0.5))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(elapsed) of \(total)")
    }

    private var specs: some View {
        let stats = PlayerQuality.snapshot(player: player)
        return HStack(alignment: .top, spacing: 0) {
            cell("FORMAT", StudioFigures.format(stats?.mimeType))
            cell("BITRATE", stats?.bitrateKbps.map { "\($0) kbps" })
            cell("RATE", stats?.sampleRateHz.map(StudioFigures.rate))
            cell("CH", stats?.channels.map(String.init))
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("nowPlaying.studioPanel")
    }

    private func cell(_ label: String, _ value: String?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.45))
            // "—" until the decoder has reported on this item: never a guess.
            Text(value ?? "—")
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// How the studio panel writes the measured figures.
enum StudioFigures {
    /// "audio/mp4a-latm" → "MP4A-LATM", "audio/opus" → "OPUS".
    static func format(_ mimeType: String?) -> String? {
        guard let mimeType, let slash = mimeType.firstIndex(of: "/") else { return nil }
        let subtype = mimeType[mimeType.index(after: slash)...]
        if subtype == "mp4a-latm" { return "AAC" }
        if subtype == "raw" { return "PCM" }
        return subtype.isEmpty ? nil : subtype.uppercased()
    }

    /// 44100 → "44.1 kHz", 48000 → "48 kHz".
    static func rate(_ hertz: Int) -> String {
        let khz = Double(hertz) / 1000
        return khz == khz.rounded() ? "\(Int(khz)) kHz" : String(format: "%.1f kHz", locale: Locale(identifier: "en_US_POSIX"), khz)
    }
}

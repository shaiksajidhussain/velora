import BitChordCore
import PlaybackPolicy
import SwiftUI

// What fills the rest of the artwork's slot in the layouts that draw the cover smaller than the
// slot, or over the banner: Typography OLED's large type, Hi-Fi Studio's panel, Vinyl Studio's
// record and tonearm, Orbit Glass's ring and neighbours, Soft Touch's sculpted well, Portrait
// Cinema's play key and the Framed presentation's mat. All of it is still: the orbit's progress
// redraws with the position (4×/s), the studio clock once a second while playing, and the tonearm
// moves once when playback starts or stops. Nothing here analyses the audio.

/// Drawn over the sleeve's slot (the card's place in the layout), above the banner.
struct PlayerSlotFill: View {
    let style: PlayerStyle
    let song: Song
    /// The slot's side.
    let side: CGFloat
    var presentation: ArtworkPresentation = .automatic

    var body: some View {
        ZStack {
            switch style {
            case .typographyFirst:
                TypographyFill(song: song, side: side)
            case .hiFiStudio:
                StudioPanel(side: side)
            case .vinyl:
                VinylDeck(side: side)
            case .orbitGlass:
                OrbitFill(side: side)
            case .softTouch:
                SoftWell(side: side)
            case .portraitCinema:
                CinemaPlayKey()
            default:
                EmptyView()
            }
            if presentation == .framed, presentation.incompatibility(with: style) == nil {
                // A white mat around the cover, like a print in a frame.
                RoundedRectangle(cornerRadius: 3)
                    .strokeBorder(Color.white.opacity(0.9), lineWidth: 6)
                    .padding(-8)
                    .frame(width: side * style.sleeveScale, height: side * style.sleeveScale)
                    .offset(style.sleeveShift(side: side))
                    .shadow(color: .black.opacity(0.3), radius: 10, y: 6)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: side, height: side)
    }
}

// MARK: - Vinyl Studio

/// The record (grooves, a sheen, the run-out) around the cover-label, and a tonearm that swings
/// onto the record when the song plays and off it when paused. Drawn once; nothing here turns.
private struct VinylDeck: View {
    let side: CGFloat

    @Environment(PlayerController.self) private var player
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().fill(Color(white: 0.06))
            ForEach(0..<14, id: \.self) { i in
                Circle().strokeBorder(Color.white.opacity(i.isMultiple(of: 3) ? 0.07 : 0.035), lineWidth: 0.6)
                    .padding(side * 0.03 + CGFloat(i) * side * 0.019)
            }
            // A still sheen across the vinyl, as a studio light would catch it.
            Circle().fill(AngularGradient(colors: [.clear, .white.opacity(0.08), .clear, .clear, .white.opacity(0.06), .clear],
                                          center: .center))
            Circle().strokeBorder(Color.black.opacity(0.6), lineWidth: 2)
            Tonearm(side: side, onRecord: player.isPlaying)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.8), value: player.isPlaying)
        }
        .frame(width: side * 0.96, height: side * 0.96)
        .shadow(color: .black.opacity(0.45), radius: 16, y: 10)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct Tonearm: View {
    let side: CGFloat
    let onRecord: Bool

    var body: some View {
        let length = side * 0.62
        ZStack(alignment: .top) {
            // The arm and its headshell, hung from the pivot.
            Capsule().fill(LinearGradient(colors: [Color(white: 0.85), Color(white: 0.55)], startPoint: .leading, endPoint: .trailing))
                .frame(width: 5, height: length)
            RoundedRectangle(cornerRadius: 2).fill(Color(white: 0.7))
                .frame(width: 12, height: 22)
                .offset(y: length - 6)
        }
        .frame(height: length + 16, alignment: .top)
        .rotationEffect(.degrees(onRecord ? 24 : 6), anchor: .top)
        .overlay(alignment: .top) {
            Circle().fill(Color(white: 0.75)).frame(width: 22, height: 22)
                .overlay(Circle().fill(Color(white: 0.4)).frame(width: 8, height: 8))
                .offset(y: -11)
        }
        .frame(width: side, height: side, alignment: .topTrailing)
        .offset(x: -side * 0.04, y: side * 0.02)
    }
}

// MARK: - Orbit Glass

/// A glass ring around the round cover with the position drawn on it, and the songs either side
/// in the queue as small covers that skip to them when tapped.
private struct OrbitFill: View {
    let side: CGFloat

    @Environment(PlayerController.self) private var player

    var body: some View {
        let cover = side * PlayerStyle.orbitGlass.sleeveScale
        let ring = cover + 30
        let neighbour = side * 0.2
        ZStack {
            Circle()
                .strokeBorder(.white.opacity(0.16), lineWidth: 12)
                .background(Circle().fill(.white.opacity(0.05)))
                .frame(width: ring, height: ring)
                .accessibilityHidden(true)
            OrbitProgress(diameter: ring - 12)
            HStack {
                neighbourCover(offset: -1, size: neighbour)
                Spacer(minLength: 0)
                neighbourCover(offset: 1, size: neighbour)
            }
            .frame(width: side + neighbour * 0.9)
        }
    }

    @ViewBuilder
    private func neighbourCover(offset: Int, size: CGFloat) -> some View {
        let index = player.currentIndex + offset
        let enabled = offset < 0 ? player.hasPrevious : player.hasNext
        if enabled, player.songs.indices.contains(index) {
            let song = player.songs[index]
            Button {
                Haptics.shared.play(offset < 0 ? .skipPrevious : .skipNext)
                offset < 0 ? player.previous() : player.next()
            } label: {
                ArtworkImage(song: song, pixels: ArtworkSize.row, cornerRadius: size / 2)
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(.white.opacity(0.3), lineWidth: 1))
                    .opacity(0.7)
                    .frame(width: max(size, 44), height: max(size, 44))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(offset < 0 ? L10n.widgetPrevious : L10n.widgetNext)
            .accessibilityValue(song.title)
            .accessibilityIdentifier(offset < 0 ? "nowPlaying.orbit.previous" : "nowPlaying.orbit.next")
        } else {
            Color.clear.frame(width: size, height: size)
        }
    }
}

/// The position on the orbit ring: its own view, so only it redraws with the position.
private struct OrbitProgress: View {
    let diameter: CGFloat
    @Environment(PlayerController.self) private var player

    var body: some View {
        let duration = max(player.duration, 0)
        let fraction = duration > 0 ? min(max(player.position / duration, 0), 1) : 0
        Circle().trim(from: 0, to: fraction)
            .stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .frame(width: diameter, height: diameter)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Soft Touch

/// The sculpted well the round cover sits in: one raised disc with a soft light and a soft shadow.
private struct SoftWell: View {
    let side: CGFloat
    var body: some View {
        let well = side * PlayerStyle.softTouch.sleeveScale + 34
        Circle()
            .fill(Color.white.opacity(0.06))
            .frame(width: well, height: well)
            .shadow(color: .black.opacity(0.45), radius: 18, x: 10, y: 10)
            .shadow(color: .white.opacity(0.08), radius: 14, x: -8, y: -8)
            .overlay(Circle().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Portrait Cinema

/// A large round play key in the middle of the poster.
private struct CinemaPlayKey: View {
    @Environment(PlayerController.self) private var player

    var body: some View {
        Button {
            Haptics.shared.play(player.playWhenReady ? .pause : .resume)
            player.togglePlayPause()
        } label: {
            Image(systemName: player.playWhenReady ? AppSymbol.pause : AppSymbol.play)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 76, height: 76)
                .glassSurface(in: Circle(), tint: .black.opacity(0.2))
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 18)
        .accessibilityLabel(player.playWhenReady ? L10n.pause : L10n.play)
        .accessibilityIdentifier("nowPlaying.cinemaPlay")
    }
}

/// Typography OLED: on pure black, the cover sits small top-left; the title, set large, fills the slot under it.
/// The credits row below keeps every action, so this type is decoration for VoiceOver.
private struct TypographyFill: View {
    let song: Song
    let side: CGFloat

    var body: some View {
        let cover = side * PlayerStyle.typographyFirst.sleeveScale
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 6) {
                Text("NOW PLAYING")
                    .font(.inter(11, .medium, relativeTo: .body))
                    .tracking(2)
                    .foregroundStyle(.white.opacity(0.55))
                Rectangle().fill(.white.opacity(0.35)).frame(width: 28, height: 1)
            }
            .padding(.leading, cover + 16)
            .padding(.top, 4)
            VStack(alignment: .leading, spacing: 8) {
                Text(song.title)
                    .font(.system(size: 44, weight: .bold, design: .serif)).fontDesign(.serif)
                    .foregroundStyle(.white)
                    .lineLimit(3)
                    .minimumScaleFactor(0.5)
                Text(song.artist)
                    .font(.system(size: 20, weight: .regular, design: .serif).italic()).fontDesign(.serif)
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
                .font(.system(size: 40, weight: .light, design: .monospaced)).fontDesign(.monospaced)
                .foregroundStyle(.white)
            Text("/ \(total)")
                .font(.system(size: 15, weight: .regular, design: .monospaced)).fontDesign(.monospaced)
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
                .font(.system(size: 9, weight: .semibold, design: .monospaced)).fontDesign(.monospaced)
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.45))
            // "—" until the decoder has reported on this item: never a guess.
            Text(value ?? "—")
                .font(.system(size: 13, weight: .medium, design: .monospaced)).fontDesign(.monospaced)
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

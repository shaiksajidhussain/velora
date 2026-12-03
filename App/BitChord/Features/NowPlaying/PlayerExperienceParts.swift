import BitChordCore
import Lyrics
import SwiftUI

// What the seven Phase 3 player layouts add around the one player: the treatment of the cover
// (inside its clip), a decoration behind it, and Living Cinema's large synced lyrics. All of it is
// still (Phase 4): nothing here moves on a clock, and nothing reads the audio.

/// Inside the sleeve's clip: reflections for Pure Liquid and Liquid Chrome, the tide line for Liquid Emerald.
struct SleeveSurface: ViewModifier {
    let style: PlayerStyle

    func body(content: Content) -> some View {
        switch style {
        case .pureLiquid:
            content.liquidSheen(in: Rectangle(), strength: 0.7)
        case .liquidChrome:
            content.liquidSheen(in: Rectangle(), strength: 0.45)
        case .liquidEmerald:
            content.mask(TideShape(phase: 0, amplitude: 9, depth: 0.88))
        default:
            content
        }
    }
}

/// Behind the cover, sized to it: the glass slab, aurora glow, chrome ring, glass orb, water or panes.
struct PlayerSleeveDecoration: View {
    let style: PlayerStyle
    /// The cover's drawn side.
    let side: CGFloat
    let accent: Color

    var body: some View {
        Group {
            switch style {
            case .pureLiquid:
                let slab = RoundedRectangle(cornerRadius: 40, style: .continuous)
                Color.clear
                    .frame(width: side + 32, height: side + 32)
                    .glassSurface(in: slab, tint: .white.opacity(0.06))
                    .liquidSheen(in: slab)
            case .auroraFlow:
                LivingAurora(colors: [accent, RGB(hex: 0x8B5CF6).color, RGB(hex: 0x38BDF8).color, RGB(hex: 0x22D3A6).color])
                .frame(width: side * 1.25, height: side * 1.25)
                .clipShape(Circle())
                .blur(radius: 40)
            case .liquidChrome:
                let ring = RoundedRectangle(cornerRadius: 26, style: .continuous)
                Color.clear
                    .frame(width: side + 20, height: side + 20)
                    .chromeRim(in: ring, width: 5)
                    .shadow(color: .black.opacity(0.5), radius: 18, y: 10)
            case .nebulaGlass:
                Circle().fill(.clear).frame(width: side + 36, height: side + 36)
                    .glassSurface(in: Circle(), tint: accent.opacity(0.12))
                    .shadow(color: accent.opacity(0.45), radius: 30)
            case .liquidEmerald:
                TideShape(phase: 0, amplitude: 7, depth: 0.0)
                    .fill(LinearGradient(colors: [accent.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom))
                    .frame(width: side * 1.3, height: side * 0.4)
                    .offset(y: side * 0.42)
            case .spatialGlass:
                ZStack {
                    ForEach(0..<2, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                            .fill(.clear)
                            .frame(width: side * 0.9, height: side * 0.9)
                            .glassSurface(in: RoundedRectangle(cornerRadius: 30, style: .continuous))
                            .rotation3DEffect(.degrees(i == 0 ? 20 : -20), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
                            .offset(x: i == 0 ? -side * 0.32 : side * 0.32, y: -12)
                            .opacity(0.8)
                    }
                }
            default:
                EmptyView()
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Living Cinema's lyrics: the line being sung and the next, large over the artwork. Drawn only
/// for synced lyrics, from their own timings (with the lyrics offset setting); nothing otherwise.
struct CinemaLyrics: View {
    let session: LyricsSession
    @Environment(PlayerController.self) private var player
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let lines = session.lines ?? []
        if settings.syncedLyrics, PlayerLyricLine.isSynced(lines) {
            TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                let position = Int(player.position * 1000) + settings.lyricsOffsetMs
                let current = LyricFocus.activeRows(lines, positionMs: position).first
                VStack(alignment: .leading, spacing: 6) {
                    if let current, !lines[current].text.isEmpty {
                        Text(lines[current].text)
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.6), radius: 10)
                            .id(current)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                        if current + 1 < lines.count {
                            Text(lines[current + 1].text)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.5))
                                .id("next-\(current)")
                        }
                    }
                }
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(.easeInOut(duration: 0.35), value: current)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("nowPlaying.cinemaLyrics")
        }
    }
}

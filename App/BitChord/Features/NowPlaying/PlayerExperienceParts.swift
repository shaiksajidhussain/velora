import BitChordCore
import Lyrics
import SwiftUI

// What the eight Phase 3 player layouts add around the one player: the treatment of the cover
// (inside its clip), a decoration behind it, and Living Cinema's large synced lyrics. Generated
// motion throughout; nothing here reads the audio.

/// Inside the sleeve's clip: reflections for Pure Liquid and Liquid Chrome, the tide line for Liquid Emerald.
struct SleeveSurface: ViewModifier {
    let style: PlayerStyle

    func body(content: Content) -> some View {
        switch style {
        case .pureLiquid:
            content.liquidSheen(in: Rectangle(), strength: 0.7)
        case .liquidChrome:
            content.liquidSheen(in: Rectangle(), strength: 0.45, phase: 0.4)
        case .liquidEmerald:
            LayoutClock { t in
                content.mask(TideShape(phase: t * 0.8, amplitude: 9, depth: 0.88))
            }
        default:
            content
        }
    }
}

/// Behind the cover, sized to it: the glass slab, aurora glow, chrome ring, orbit, water, panes or corona.
struct PlayerSleeveDecoration: View {
    let style: PlayerStyle
    /// The cover's drawn side.
    let side: CGFloat
    let accent: Color

    static func moves(_ style: PlayerStyle) -> Bool {
        switch style {
        case .pureLiquid, .auroraFlow, .liquidChrome, .nebulaGlass, .liquidEmerald, .crimsonEclipse: true
        default: false
        }
    }

    var body: some View {
        Group {
            switch style {
            case .pureLiquid:
                let slab = RoundedRectangle(cornerRadius: 40, style: .continuous)
                Color.clear
                    .frame(width: side + 32, height: side + 32)
                    .glassSurface(in: slab, tint: .white.opacity(0.06))
                    .liquidSheen(in: slab, phase: 0.3)
            case .auroraFlow:
                LayoutClock { t in
                    AuroraFrame(t: t * 0.3, colors: [accent, RGB(hex: 0x8B5CF6).color, RGB(hex: 0x38BDF8).color, RGB(hex: 0x22D3A6).color])
                }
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
                LayoutClock { t in
                    ZStack {
                        Circle().fill(.clear).frame(width: side + 36, height: side + 36)
                            .glassSurface(in: Circle(), tint: accent.opacity(0.12))
                        ForEach(0..<3, id: \.self) { i in
                            Circle().fill(.white).frame(width: 5, height: 5)
                                .shadow(color: accent, radius: 5)
                                .offset(x: side / 2 + 34)
                                .rotationEffect(.radians(t * (0.25 + Double(i) * 0.1) + Double(i) * 2.1))
                        }
                    }
                }
                .shadow(color: accent.opacity(0.45), radius: 30)
            case .liquidEmerald:
                LayoutClock { t in
                    TideShape(phase: -t * 0.6, amplitude: 7, depth: 0.0)
                        .fill(LinearGradient(colors: [accent.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom))
                        .frame(width: side * 1.3, height: side * 0.4)
                        .offset(y: side * 0.42)
                }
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
            case .crimsonEclipse:
                LayoutClock { t in
                    Circle()
                        .stroke(AngularGradient(colors: [accent, accent.opacity(0.1), RGB(hex: 0xFF8A3D).color, accent.opacity(0.05), accent],
                                                center: .center, angle: .degrees(t * 12)), lineWidth: 22)
                        .frame(width: side + 30, height: side + 30)
                        .blur(radius: 18)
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

import AppIntents
import SwiftUI
import UIKit
import WidgetKit

// Widgets drawn in the app's design: Dot Matrix, Neo Brutalism, or a plain dark look.
// Compiled into the app too, for the debug gallery.

extension Color {
    init(widgetHex hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

extension WidgetStyle {
    var isDot: Bool { line == "dot" }
    var isBrutal: Bool { line == "brutal" }
    var ink: Color { light ? .black : .white }
    var canvasColor: Color { Color(widgetHex: canvas) }
    var elevatedColor: Color { Color(widgetHex: elevated) }
    var accentColor: Color { Color(widgetHex: accent) }
    var onAccent: Color {
        let luminance = 0.2126 * Double((accent >> 16) & 0xFF) + 0.7152 * Double((accent >> 8) & 0xFF) + 0.0722 * Double(accent & 0xFF)
        return luminance > 115 ? .black : .white
    }
}

private extension Image {
    /// Keeps a cover a picture, not a white block, on a tinted Home Screen (iOS 18).
    @ViewBuilder
    func desaturatedWhenTinted() -> some View {
        if #available(iOS 18.0, *) {
            widgetAccentedRenderingMode(.desaturated)
        } else {
            self
        }
    }
}

/// A heading in the design's lettering.
private struct LineTitle: View {
    let style: WidgetStyle
    let text: String
    var size: CGFloat = 14

    var body: some View {
        if style.isDot, DotText.canDraw(text) {
            DotText(text: text, height: size * 0.82)
        } else if style.isBrutal {
            Text(text.uppercased()).font(.system(size: size, weight: .black)).lineLimit(1).minimumScaleFactor(0.6)
        } else {
            Text(text).font(.system(size: size, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
        }
    }
}

private struct LineBackground: View {
    let style: WidgetStyle

    var body: some View {
        ZStack {
            style.canvasColor
            if style.line != nil {
                Canvas { context, size in
                    var path = Path()
                    if style.isDot {
                        for x in stride(from: 7.0, to: size.width, by: 14) {
                            for y in stride(from: 7.0, to: size.height, by: 14) { path.addEllipse(in: CGRect(x: x, y: y, width: 2, height: 2)) }
                        }
                        context.fill(path, with: .color(style.ink.opacity(0.16)))
                    } else {
                        for x in stride(from: 0.0, through: size.width, by: 22) { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)) }
                        for y in stride(from: 0.0, through: size.height, by: 22) { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)) }
                        context.stroke(path, with: .color(style.ink.opacity(0.11)), lineWidth: 1)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A card in the design's shape. On a tinted or clear Home Screen fills turn into solid white,
/// so only the outline is kept there.
private struct LinePlate: View {
    let style: WidgetStyle
    var fill: Color
    var radius: CGFloat = 16

    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        if mode != .fullColor {
            RoundedRectangle(cornerRadius: style.isBrutal ? 0 : radius).strokeBorder(.white.opacity(0.5), lineWidth: 1.5)
        } else if style.isBrutal {
            ZStack {
                Rectangle().fill(style.ink).offset(x: 3, y: 3)
                Rectangle().fill(fill)
                Rectangle().strokeBorder(style.ink, lineWidth: 2.5)
            }
        } else {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill)
        }
    }
}

/// A cover: a greyscale disc in Dot Matrix, a bordered block in Neo Brutalism.
private struct WidgetLineCover: View {
    let style: WidgetStyle
    var image: UIImage?
    var side: CGFloat

    var body: some View {
        let picture = ZStack {
            style.elevatedColor
            if let image {
                Image(uiImage: image).resizable().desaturatedWhenTinted().aspectRatio(contentMode: .fill)
            } else {
                Image(systemName: "music.note").font(.system(size: side * 0.36, weight: .semibold)).foregroundStyle(style.ink.opacity(0.6))
            }
        }
        .frame(width: side, height: side)
        Group {
            if style.isDot {
                picture.grayscale(1).clipShape(Circle())
                    .overlay(Circle().fill(style.accentColor).frame(width: side * 0.1, height: side * 0.1))
            } else if style.isBrutal {
                picture.clipped().overlay(Rectangle().strokeBorder(style.ink, lineWidth: 2.5))
                    .background(Rectangle().fill(style.ink).offset(x: 3, y: 3))
            } else {
                picture.clipShape(RoundedRectangle(cornerRadius: side * 0.16, style: .continuous))
            }
        }
        .accessibilityHidden(true)
    }
}

private struct LineKeyButton<Intent: AppIntent>: View {
    let style: WidgetStyle
    let intent: Intent
    let symbol: String
    let label: String
    var side: CGFloat = 34
    var primary = false
    var active = false
    var live = true
    var opacity = 1.0

    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        let icon = Image(systemName: symbol)
            .font(.system(size: side * 0.4, weight: .bold))
            .foregroundStyle(primary && mode == .fullColor ? style.onAccent : (active ? style.accentColor : style.ink))
            .opacity(opacity)
            .frame(width: side, height: side)
            .background { LinePlate(style: style, fill: primary ? style.accentColor : style.elevatedColor, radius: side / 2) }
            .contentShape(Rectangle())
        if live {
            Button(intent: intent) { icon }.buttonStyle(.plain).accessibilityLabel(label)
        } else {
            icon.accessibilityLabel(label)
        }
    }
}

extension View {
    /// The design's backdrop behind a widget, or behind its stand-in inside the app.
    @ViewBuilder
    func lineWidgetBackground(_ style: WidgetStyle, _ canvas: WidgetCanvas) -> some View {
        switch canvas {
        case .widgetKit:
            containerBackground(for: .widget) { LineBackground(style: style) }
        case .inline:
            background { LineBackground(style: style) }.clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }
}

// MARK: - Now playing

struct LineNowPlayingView: View {
    enum Size { case square, wide, row }

    let size: Size
    let style: WidgetStyle
    var snapshot: NowPlayingSnapshot?
    var art: WidgetArt?
    var canvas: WidgetCanvas = .widgetKit

    var body: some View {
        let face = WidgetFace(snapshot)
        Group {
            switch size {
            case .square: square(face)
            case .wide: wide(face)
            case .row: row(face)
            }
        }
        .foregroundStyle(style.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .lineWidgetBackground(style, canvas)
        .widgetURL(SharedConstants.openPlayerURL)
    }

    private func title(_ face: WidgetFace, lines: Int = 1) -> some View {
        Text(style.isBrutal ? face.title.uppercased() : face.title)
            .font(.system(size: 14, weight: style.isBrutal ? .black : .semibold))
            .lineLimit(lines)
            .minimumScaleFactor(0.7)
    }

    @ViewBuilder
    private func artist(_ face: WidgetFace) -> some View {
        if face.hasTrack, let artist = face.artist {
            Text(artist).font(.system(size: 12, weight: .medium)).opacity(0.7).lineLimit(1)
        }
    }

    private func transport(_ face: WidgetFace, side: CGFloat) -> some View {
        HStack(spacing: 10) {
            LineKeyButton(style: style, intent: PreviousTrackIntent(), symbol: "backward.fill", label: SharedStrings.widgetPrevious,
                          side: side, live: face.hasTrack, opacity: face.opacity(.previous))
            LineKeyButton(style: style, intent: TogglePlaybackIntent(), symbol: face.toggleSymbol, label: face.toggleLabel,
                          side: side, primary: true, live: face.hasTrack, opacity: face.opacity(.togglePlayPause))
            LineKeyButton(style: style, intent: NextTrackIntent(), symbol: "forward.fill", label: SharedStrings.widgetNext,
                          side: side, live: face.hasTrack, opacity: face.opacity(.next))
        }
    }

    private func square(_ face: WidgetFace) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            WidgetLineCover(style: style, image: art?.cover, side: 54)
            title(face).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            transport(face, side: 34).frame(maxWidth: .infinity)
        }
        .padding(14)
    }

    private func wide(_ face: WidgetFace) -> some View {
        HStack(spacing: 16) {
            WidgetLineCover(style: style, image: art?.cover, side: 116)
            VStack(alignment: .leading, spacing: 4) {
                LineTitle(style: style, text: "Now playing", size: 11).foregroundStyle(style.accentColor)
                title(face, lines: 2)
                artist(face)
                Spacer(minLength: 0)
                transport(face, side: 38)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
    }

    private func row(_ face: WidgetFace) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                WidgetLineCover(style: style, image: art?.cover, side: 60)
                VStack(alignment: .leading, spacing: 3) {
                    title(face)
                    artist(face)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 0) {
                LineKeyButton(style: style, intent: ToggleLikeIntent(), symbol: face.likeSymbol, label: face.likeLabel,
                              active: face.isLiked, live: face.hasTrack, opacity: face.opacity(.like))
                Spacer(minLength: 0)
                LineKeyButton(style: style, intent: PreviousTrackIntent(), symbol: "backward.fill", label: SharedStrings.widgetPrevious,
                              live: face.hasTrack, opacity: face.opacity(.previous))
                Spacer(minLength: 0)
                LineKeyButton(style: style, intent: TogglePlaybackIntent(), symbol: face.toggleSymbol, label: face.toggleLabel,
                              side: 40, primary: true, live: face.hasTrack, opacity: face.opacity(.togglePlayPause))
                Spacer(minLength: 0)
                LineKeyButton(style: style, intent: NextTrackIntent(), symbol: "forward.fill", label: SharedStrings.widgetNext,
                              live: face.hasTrack, opacity: face.opacity(.next))
                Spacer(minLength: 0)
                LineKeyButton(style: style, intent: ToggleShuffleIntent(), symbol: "shuffle", label: face.shuffleLabel,
                              active: face.shuffleEnabled, live: face.hasTrack, opacity: face.opacity(.shuffle))
            }
        }
        .padding(16)
    }
}

// MARK: - Library

struct LibraryWidgetView: View {
    struct Tile: Hashable {
        var title: String
        var detail: String
        var symbol: String
        var link: URL
        var artworkFileName: String?
    }

    let style: WidgetStyle
    var library: WidgetLibrary
    var large: Bool
    var canvas: WidgetCanvas = .widgetKit

    /// Liked Songs and Downloads first, then the daily mixes, then History and Replay as room allows.
    static func tiles(_ library: WidgetLibrary, limit: Int) -> [Tile] {
        var tiles = [
            Tile(title: SharedStrings.widgetLikedSongs, detail: "", symbol: "heart.fill", link: URL(string: "bitchord://playlist?id=LM")!),
            Tile(title: SharedStrings.widgetDownloads, detail: library.downloadCount > 0 ? "\(library.downloadCount)" : "",
                 symbol: "arrow.down.circle.fill", link: URL(string: "bitchord://downloads")!),
        ]
        tiles += library.mixes.map { Tile(title: $0.title, detail: "", symbol: "shuffle", link: $0.link, artworkFileName: $0.artworkFileName) }
        tiles += [
            Tile(title: SharedStrings.widgetHistory, detail: "", symbol: "clock.fill", link: URL(string: "bitchord://history")!),
            Tile(title: SharedStrings.widgetReplay, detail: "", symbol: "chart.bar.fill", link: URL(string: "bitchord://replay")!),
        ]
        return Array(tiles.prefix(limit))
    }

    var body: some View {
        let columns = large ? 2 : 4
        let tiles = Self.tiles(library, limit: large ? 6 : 4)
        VStack(alignment: .leading, spacing: 10) {
            LineTitle(style: style, text: SharedStrings.widgetLibraryLabel, size: large ? 20 : 15)
            ForEach(0..<((tiles.count + columns - 1) / columns), id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row * columns..<min((row + 1) * columns, tiles.count), id: \.self) { index in
                        Link(destination: tiles[index].link) { tile(tiles[index], index: index) }
                    }
                }
            }
        }
        .foregroundStyle(style.ink)
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .lineWidgetBackground(style, canvas)
    }

    private func tile(_ tile: Tile, index: Int) -> some View {
        // Neo Brutalism's coloured blocks take black ink.
        let blocks: [Color] = [style.accentColor, Color(widgetHex: 0x8EC9FF), Color(widgetHex: 0xFF9ECF), Color(widgetHex: 0xB8F25C),
                               Color(widgetHex: 0xFFD93D), Color(widgetHex: 0xFFFDF4)]
        let ink: Color = style.isBrutal ? (index == 0 ? style.onAccent : .black) : style.ink
        let image = tile.artworkFileName.flatMap(WidgetArt.image(named:))
        return VStack(alignment: .leading, spacing: 4) {
            if let image {
                WidgetLineCover(style: style, image: image, side: large ? 44 : 34)
            } else {
                Image(systemName: tile.symbol)
                    .font(.system(size: large ? 26 : 19, weight: .bold))
                    .foregroundStyle(style.isBrutal ? ink : style.accentColor)
                    .frame(height: large ? 44 : 34)
            }
            Spacer(minLength: 0)
            Text(style.isBrutal ? tile.title.uppercased() : tile.title)
                .font(.system(size: large ? 13 : 10.5, weight: style.isBrutal ? .black : .semibold))
                // One long word shrinks to fit instead of breaking in the middle.
                .lineLimit(tile.title.contains(" ") ? 2 : 1)
                .multilineTextAlignment(.leading)
                .minimumScaleFactor(0.7)
            if large, !tile.detail.isEmpty {
                Text(tile.detail).font(.system(size: 11, weight: .medium)).opacity(0.7)
            }
        }
        .foregroundStyle(ink)
        .padding(large ? 10 : 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { LinePlate(style: style, fill: style.isBrutal ? blocks[index % blocks.count] : style.elevatedColor) }
    }
}

// MARK: - Monthly Pulse

struct PulseWidgetView: View {
    let style: WidgetStyle
    var library: WidgetLibrary
    var large: Bool
    var canvas: WidgetCanvas = .widgetKit
    var date = Date()

    var body: some View {
        let current = library.month == WidgetLibrary.monthKey(date) && !library.topTracks.isEmpty
        VStack(alignment: .leading, spacing: 10) {
            LineTitle(style: style, text: SharedStrings.widgetPulseLabel, size: large ? 20 : 14)
                .foregroundStyle(style.accentColor)
            if !current {
                Spacer(minLength: 0)
                Text(SharedStrings.widgetPulseEmpty).font(.system(size: 14, weight: .semibold))
                Spacer(minLength: 0)
            } else if large {
                minutes(size: 52)
                ForEach(Array(library.topTracks.prefix(4).enumerated()), id: \.offset) { index, track in
                    trackRow(track, rank: index + 1, side: 38)
                }
                Spacer(minLength: 0)
                artistLine
            } else {
                HStack(alignment: .center, spacing: 14) {
                    minutes(size: 40).frame(width: 112, alignment: .leading)
                    VStack(alignment: .leading, spacing: 10) {
                        trackRow(library.topTracks[0], rank: nil, side: 48)
                        artistLine
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .foregroundStyle(style.ink)
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .dynamicTypeSize(...DynamicTypeSize.large)
        .lineWidgetBackground(style, canvas)
        .widgetURL(URL(string: "bitchord://replay"))
    }

    private func minutes(size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            LineTitle(style: style, text: "\(library.minutes)", size: size)
            Text(SharedStrings.widgetPulseMinutes).font(.system(size: 11, weight: .medium)).opacity(0.7)
        }
    }

    private func trackRow(_ track: WidgetLibrary.Track, rank: Int?, side: CGFloat) -> some View {
        HStack(spacing: 10) {
            if let rank { Text("\(rank)").font(.system(size: 14, weight: .black)).frame(width: 14) }
            WidgetLineCover(style: style, image: track.artworkFileName.flatMap(WidgetArt.image(named:)), side: side)
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text(track.artist).font(.system(size: 11)).opacity(0.7).lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private var artistLine: some View {
        if let artist = library.topArtist {
            Text("\(SharedStrings.widgetTopArtist): \(artist)").font(.system(size: 12, weight: .semibold)).lineLimit(1)
        }
    }
}

// MARK: - Lock Screen

struct LockToggleView: View {
    var snapshot: NowPlayingSnapshot?

    var body: some View {
        let face = WidgetFace(snapshot)
        let icon = ZStack {
            AccessoryWidgetBackground()
            Image(systemName: face.toggleSymbol).font(.system(size: 22, weight: .bold))
        }
        if face.hasTrack {
            Button(intent: TogglePlaybackIntent()) { icon }.buttonStyle(.plain).accessibilityLabel(face.toggleLabel)
        } else {
            // Nothing to control yet: the tap opens the app.
            icon.accessibilityLabel(face.toggleLabel)
        }
    }
}

struct LockNowPlayingView: View {
    var snapshot: NowPlayingSnapshot?

    var body: some View {
        let face = WidgetFace(snapshot)
        VStack(alignment: .leading, spacing: 1) {
            Text(face.title).font(.headline).lineLimit(1).widgetAccentable()
            if face.hasTrack {
                Text(face.artist ?? "").font(.caption).lineLimit(1).opacity(0.8)
                HStack(spacing: 0) {
                    key(PreviousTrackIntent(), "backward.fill", SharedStrings.widgetPrevious, face.opacity(.previous))
                    key(TogglePlaybackIntent(), face.toggleSymbol, face.toggleLabel, 1)
                    key(NextTrackIntent(), "forward.fill", SharedStrings.widgetNext, face.opacity(.next))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func key<Intent: AppIntent>(_ intent: Intent, _ symbol: String, _ label: String, _ opacity: Double) -> some View {
        Button(intent: intent) {
            Image(systemName: symbol).font(.system(size: 17, weight: .bold)).opacity(opacity)
                .frame(maxWidth: .infinity, minHeight: 24).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

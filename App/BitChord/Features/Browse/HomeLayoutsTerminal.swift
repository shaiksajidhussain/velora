import BitChordCore
import SwiftUI

// Six Home layouts in the manner of old computers. They draw the feed HomeScreen loads, with the
// same open and menu actions, each in its own structure: a shell session, instrument panels, a
// sci-fi readout, plain text, desktop windows and a DOS file manager.

extension HomeStyle {
    static let terminals: [HomeStyle] = [.matrixTerminal, .amberCRT, .cyberTerminal, .unixMinimal, .retroSystem, .dosClassic]

    var terminalLook: TerminalLook? {
        switch self {
        case .matrixTerminal: .matrix
        case .amberCRT: .amber
        case .cyberTerminal: .cyber
        case .unixMinimal: .unix
        case .retroSystem: .retro
        case .dosClassic: .dos
        default: nil
        }
    }

    var isTerminal: Bool { terminalLook != nil }
}

private let gutter: CGFloat = 18

/// A shelf title as a command-line name: "Albums & singles" becomes "albums_singles".
func terminalSlug(_ title: String) -> String {
    let words = title.lowercased().split { !$0.isLetter && !$0.isNumber }
    return words.isEmpty ? "music" : words.prefix(4).joined(separator: "_")
}

private extension View {
    func terminalCard(_ item: ShelfItem, id: String = "shelfCard", onOpen: @escaping (ShelfItem) -> Void,
                      onMenu: ((ShelfItem) -> Void)?) -> some View {
        cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(id)
    }
}

// MARK: - Headings

struct TerminalShelfHeader: View {
    let style: HomeStyle
    let shelf: HomeShelf

    var body: some View {
        let kit = TerminalKit.current(style.terminalLook ?? .matrix)
        let title = ShelfLocalization.title(shelf.title)
        Group {
            switch kit.look {
            case .matrix:
                Text("\(Text("velora:~$ ").foregroundStyle(kit.dim))\(Text("ls \(terminalSlug(title))").bold())")
            case .cyber:
                Text("// \(title.uppercased())").bold().tracking(2).foregroundStyle(kit.accent)
            case .unix:
                Text("# \(title.lowercased())").foregroundStyle(kit.dim)
            default:
                Text(title.uppercased()).bold().foregroundStyle(kit.accent)
            }
        }
        .font(kit.font(.footnote))
        .foregroundStyle(kit.ink)
        .lineLimit(1)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isHeader)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, gutter)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }
}

// MARK: - Shelves

struct TerminalShelfRow: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let index: Int
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    var body: some View {
        let kit = TerminalKit.current(style.terminalLook ?? .matrix)
        let title = ShelfLocalization.title(shelf.title)
        Group {
            switch kit.look {
            case .matrix, .cyber, .unix:
                VStack(alignment: .leading, spacing: 0) {
                    TerminalShelfHeader(style: style, shelf: shelf)
                    lists(kit, inset: 0, boxWidth: width - gutter * 2)
                }
            case .amber:
                TerminalPanel(kit: kit, title: title.uppercased(), padding: 8) {
                    if shelf.isMostlySongs { lists(kit, inset: 16, boxWidth: width - gutter * 2 - 16) } else { presets(kit) }
                }
                .padding(.horizontal, gutter)
            case .retro:
                TerminalPanel(kit: kit, title: "\(title) — \(shelf.items.count) items", padding: 8) {
                    if shelf.isMostlySongs { lists(kit, inset: 16, boxWidth: width - gutter * 2 - 16) } else { folders(kit) }
                }
                .padding(.horizontal, gutter)
            case .dos:
                TerminalPanel(kit: kit, title: "C:\\MUSIC\\\(terminalSlug(title).uppercased())", padding: 8) {
                    lists(kit, inset: 16, boxWidth: width - gutter * 2 - 16)
                }
                .padding(.horizontal, gutter)
            }
        }
        .foregroundStyle(kit.ink)
        .padding(.bottom, 20)
    }

    /// Numbered rows, a page at a time, the next page a swipe away.
    private func lists(_ kit: TerminalKit, inset: CGFloat, boxWidth: CGFloat) -> some View {
        let perPage = kit.options.density.rowsPerPage
        let pages = stride(from: 0, to: shelf.items.count, by: perPage).map { start in
            (start, Array(shelf.items[start..<min(start + perPage, shelf.items.count)]))
        }
        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: BrowseMetrics.gutter * 2) {
                ForEach(pages, id: \.0) { start, items in
                    VStack(spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.offset) { offset, item in
                            TerminalRow(kit: kit, number: start + offset + 1, item: item, onMenu: onMenu)
                                .terminalCard(item, onOpen: onOpen, onMenu: onMenu)
                        }
                    }
                    // A full page each: a peek of the next reads as a stray column of numbers.
                    .frame(width: max(boxWidth, 200))
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, inset == 0 ? gutter : 0)
        }
        .scrollTargetBehavior(.viewAligned)
    }

    /// Amber CRT's collections: preset keys, three to a row.
    private func presets(_ kit: TerminalKit) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(Array(shelf.items.prefix(9).enumerated()), id: \.offset) { _, item in
                VStack(spacing: 4) {
                    if kit.options.artwork == .large {
                        TerminalCover(kit: kit, url: item.thumbnailUrl, pixels: ArtworkSize.card).aspectRatio(1, contentMode: .fit)
                    }
                    Text(item.title.uppercased()).font(kit.font(.caption, .bold)).lineLimit(2).multilineTextAlignment(.center)
                }
                .padding(6)
                .frame(maxWidth: .infinity, minHeight: 56)
                .overlay { Rectangle().strokeBorder(kit.ink, lineWidth: 1) }
                .contentShape(Rectangle())
                .terminalCard(item, onOpen: onOpen, onMenu: onMenu)
            }
        }
    }

    /// Retro System's collections: folders, four to a row.
    private func folders(_ kit: TerminalKit) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top), count: 4), spacing: 12) {
            ForEach(Array(shelf.items.prefix(8).enumerated()), id: \.offset) { _, item in
                VStack(spacing: 6) {
                    TerminalFolder(kit: kit, art: kit.options.artwork == .hidden ? nil : item.thumbnailUrl)
                        .frame(width: 52, height: kit.options.artwork == .large ? 56 : 42)
                    Text(item.title).font(kit.font(.caption2)).lineLimit(2).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .terminalCard(item, onOpen: onOpen, onMenu: onMenu)
            }
        }
    }
}

/// A desktop folder, with the cover on its face when artwork is on.
struct TerminalFolder: View {
    let kit: TerminalKit
    let art: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle().fill(kit.ink).frame(width: 22, height: 6)
            ZStack {
                kit.screen
                if let art { TerminalCover(kit: kit, url: art, pixels: ArtworkSize.card).padding(4) }
            }
            .overlay { Rectangle().strokeBorder(kit.ink, lineWidth: 2) }
        }
        .accessibilityHidden(true)
    }
}

/// One numbered line, written the way its look writes lists.
struct TerminalRow: View {
    let kit: TerminalKit
    let number: Int
    let item: ShelfItem
    var onMenu: ((ShelfItem) -> Void)?

    private var isSong: Bool { item.videoId != nil }

    private var index: String {
        switch kit.look {
        case .cyber: String(format: "0x%02X", number)
        case .matrix: String(format: "%02d", number)
        case .unix: "\(number)"
        case .dos: isSong ? "♪" : "▸"
        default: "\(number)."
        }
    }

    private var name: String {
        switch kit.look {
        case .dos:
            isSong ? item.title.uppercased() + ".MP3" : "\\" + item.title.uppercased()
        case .matrix:
            isSong ? item.title : item.title + "/"
        case .amber:
            item.title.uppercased()
        default:
            item.title
        }
    }

    var body: some View {
        let highlighted = number == 1 && (kit.look == .amber || kit.look == .retro)
        let back = highlighted ? kit.ink : Color.clear
        let front = highlighted ? kit.screen : kit.ink
        let quiet = highlighted ? kit.screen : kit.dim
        HStack(spacing: 10) {
            Text(index)
                .font(kit.font(.caption, .bold))
                .foregroundStyle(kit.look == .cyber ? kit.accent : quiet)
                .frame(minWidth: 24, alignment: .leading)
                .accessibilityHidden(true)
            // Unix Minimal shows no artwork unless it is asked for large.
            if kit.options.artwork != .hidden, kit.look != .unix || kit.options.artwork == .large {
                let side = kit.options.artwork == .large ? kit.rowHeight - 6 : min(28, kit.rowHeight - 10)
                TerminalCover(kit: kit, url: item.thumbnailUrl).frame(width: side, height: side)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(name).font(kit.font(.subheadline, isSong ? .regular : .semibold)).lineLimit(1)
                if kit.options.density != .dense {
                    let sub = ShelfLocalization.cardSubtitle(item.subtitle)
                    if !sub.isEmpty { Text(sub).font(kit.font(.caption2)).foregroundStyle(quiet).lineLimit(1) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let onMenu, item.hasCardMenu {
                Button { onMenu(item) } label: {
                    Text("···").font(kit.font(.subheadline, .bold)).frame(width: 36, height: kit.rowHeight).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("More for \(item.title)")
            }
        }
        .foregroundStyle(front)
        .padding(.horizontal, highlighted ? 4 : 0)
        .frame(minHeight: kit.rowHeight)
        .background(back)
        .overlay(alignment: .bottom) {
            if kit.look == .cyber || kit.look == .matrix {
                Rectangle().fill(kit.faint).frame(height: 0.5)
            }
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Openings

/// The top of a terminal Home: what is playing, in the layout's own manner, then the first shelf.
struct TerminalHomeHero: View {
    let style: HomeStyle
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    @Environment(AppModel.self) private var model

    var body: some View {
        let kit = TerminalKit.current(style.terminalLook ?? .matrix)
        VStack(alignment: .leading, spacing: 0) {
            opening(kit)
                .foregroundStyle(kit.ink)
                .padding(.horizontal, gutter)
                .padding(.top, 8)
                .padding(.bottom, 18)
            TerminalShelfRow(style: style, shelf: shelf, index: 0, width: width, onOpen: onOpen, onMenu: onMenu)
        }
    }

    @ViewBuilder
    private func opening(_ kit: TerminalKit) -> some View {
        switch kit.look {
        case .matrix:
            VStack(alignment: .leading, spacing: 10) {
                Text("VELORA tty1 · connected").font(kit.font(.caption)).foregroundStyle(kit.dim)
                prompt(kit, "now --resume")
                nowBox(kit, title: nil)
            }
        case .amber:
            VStack(alignment: .leading, spacing: 10) {
                heading(kit, "VELORA/AMBER", trailing: Date.now.formatted(date: .omitted, time: .shortened))
                nowBox(kit, title: "ON AIR")
            }
        case .cyber:
            VStack(alignment: .leading, spacing: 10) {
                heading(kit, "VELORA//SYS", trailing: "● LINK OK")
                Text("// ACTIVE STREAM").font(kit.font(.caption, .bold)).tracking(2).foregroundStyle(kit.accent)
                nowBox(kit, title: nil)
            }
        case .unix:
            VStack(alignment: .leading, spacing: 10) {
                Text("$ velora").font(kit.font(.subheadline))
                Text("# playing").font(kit.font(.footnote)).foregroundStyle(kit.dim).padding(.top, 8)
                nowBox(kit, title: nil)
            }
        case .retro:
            nowBox(kit, title: "Now Playing")
        case .dos:
            VStack(alignment: .leading, spacing: 10) {
                Text("C:\\MUSIC>_").font(kit.font(.subheadline, .bold)).accessibilityLabel("Music")
                nowBox(kit, title: "NOW PLAYING")
            }
        }
    }

    private func prompt(_ kit: TerminalKit, _ command: String) -> some View {
        Text("\(Text("velora:~$ ").foregroundStyle(kit.dim))\(Text(command).bold())")
            .font(kit.font(.footnote))
            .accessibilityHidden(true)
    }

    private func heading(_ kit: TerminalKit, _ title: String, trailing: String) -> some View {
        HStack {
            Text(title).font(kit.font(.title2, .heavy)).foregroundStyle(kit.accent).lineLimit(1)
                .minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
            Spacer()
            Text(trailing).font(kit.font(.caption)).foregroundStyle(kit.dim)
        }
    }

    /// What's playing, with the transport; before anything has played, the shelf's first pick.
    @ViewBuilder
    private func nowBox(_ kit: TerminalKit, title: String?) -> some View {
        let player = model.player
        let song = player.currentSong
        if let lead = shelf.items.first {
            TerminalPanel(kit: kit, title: title) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        if kit.options.artwork != .hidden, kit.look != .unix || kit.options.artwork == .large {
                            let side: CGFloat = kit.options.artwork == .large ? 84 : 52
                            TerminalCover(kit: kit, url: song?.thumbnailUrl ?? lead.thumbnailUrl, pixels: ArtworkSize.card)
                                .frame(width: side, height: side)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(song?.title ?? lead.title).font(kit.font(.headline, .bold)).lineLimit(2)
                            Text(song?.artist ?? ShelfLocalization.cardSubtitle(lead.subtitle))
                                .font(kit.font(.caption)).foregroundStyle(kit.dim).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    if song != nil { TerminalHomeProgress(kit: kit) }
                    HStack(spacing: 8) {
                        if song != nil {
                            TerminalKey(kit: kit, text: "|◀◀", label: "Previous") { _ = player.previous() }
                        }
                        TerminalKey(kit: kit, text: player.isPlaying ? "PAUSE" : "▶ PLAY",
                                    label: player.isPlaying ? "Pause" : "Play", filled: true) {
                            if song != nil { player.togglePlayPause() } else { onOpen(lead) }
                        }
                        if song != nil {
                            TerminalKey(kit: kit, text: "▶▶|", label: "Next") { _ = player.next() }
                        }
                    }
                }
            }
        }
    }
}

/// The playing song's bar and times. On its own, so the position redraws only this.
private struct TerminalHomeProgress: View {
    let kit: TerminalKit
    @Environment(AppModel.self) private var model

    var body: some View {
        let position = model.player.position
        let duration = model.player.duration
        HStack(spacing: 8) {
            TerminalSegments(kit: kit, fraction: duration > 0 ? position / duration : 0, count: 20)
            Text("\(terminalTime(position))/\(terminalTime(duration))").font(kit.font(.caption2)).foregroundStyle(kit.dim).fixedSize()
        }
    }
}

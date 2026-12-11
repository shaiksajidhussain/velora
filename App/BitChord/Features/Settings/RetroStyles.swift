import SwiftUI

/// Retro Styles: the Terminal collection as one-tap looks, beside the Experience Packs. Each sets
/// the Home, player and Library layouts, the mini player and the theme together; every part can
/// still be changed on its own afterwards.
enum RetroStyle: String, CaseIterable, Identifiable, Sendable {
    case matrix, amber, cyber, unix, retro, dos

    var id: String { rawValue }

    var title: String { home.title }

    var home: HomeStyle {
        switch self {
        case .matrix: .matrixTerminal
        case .amber: .amberCRT
        case .cyber: .cyberTerminal
        case .unix: .unixMinimal
        case .retro: .retroSystem
        case .dos: .dosClassic
        }
    }

    var player: PlayerStyle {
        switch self {
        case .matrix, .cyber, .dos: .processMonitor
        case .amber: .scope
        case .unix: .manPage
        case .retro: .mediaWindow
        }
    }

    var library: LibraryAppearance {
        switch self {
        case .matrix, .amber, .cyber, .dos: .directoryTree
        case .unix: .sortableTable
        case .retro: .desktopFolders
        }
    }

    var theme: ThemeID {
        switch self {
        case .matrix: .terminalGreen
        case .amber: .terminalAmber
        case .cyber: .terminalCyan
        case .unix: .terminalPaper
        case .retro: .terminalBeige
        case .dos: .terminalDOS
        }
    }

    @MainActor func matches(_ store: AppearanceStore) -> Bool {
        store.homeStyle == home && store.playerStyle == player && store.libraryAppearance == library && store.theme == theme
    }

    /// The player, Library and bars take the Home layout's colours, so the whole app agrees.
    @MainActor func apply(to store: AppearanceStore) {
        store.theme = theme
        store.background = .themeCanvas
        store.homeStyle = home
        store.playerStyle = player
        store.libraryAppearance = library
        store.miniPlayerStyle = .default
        store.terminal.phosphor = .layout
        store.terminal.matchesBars = true
        store.layoutColors = false
        store.experience = nil
    }
}

/// The strip of Retro Styles in the Appearance sheet.
struct RetroStyleStrip: View {
    @Bindable private var appearance = AppearanceStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Retro Styles").font(.subheadline.weight(.semibold)).padding(.horizontal, Space.inset)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(RetroStyle.allCases) { style in
                        card(style)
                    }
                }
                .padding(.horizontal, Space.inset)
            }
        }
    }

    private func card(_ style: RetroStyle) -> some View {
        let kit = TerminalKit.current(style.home.terminalLook ?? .matrix)
        let selected = style.matches(appearance)
        return Button {
            Haptics.shared.play(.select)
            withAnimation(Motion.palette) { style.apply(to: appearance) }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(">_").font(.system(size: 22, weight: .bold, design: .monospaced)).foregroundStyle(kit.accent)
                    ForEach([0.9, 0.65, 0.75], id: \.self) { width in
                        Rectangle().fill(kit.dim).frame(width: 90 * width, height: 4)
                    }
                    TerminalSegments(kit: kit, fraction: 0.45, count: 9, height: 8)
                }
                .padding(14)
                .frame(width: 132, height: 112, alignment: .leading)
                .background(kit.screen)
                .overlay { TerminalFrame(kit: kit).padding(6) }
                .overlay {
                    Rectangle().strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.15), lineWidth: selected ? 3 : 0.5)
                }
                Text(style.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
            }
            .frame(width: 132)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(style.title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("retro.\(style.rawValue)")
    }
}

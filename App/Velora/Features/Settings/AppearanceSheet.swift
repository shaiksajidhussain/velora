import VeloraCore
import SwiftUI
import Theming

/// The palette button's sheet (Home's header, as in the original VELORA Home): every appearance
/// gallery behind one live preview of what is chosen now — Experience Packs, theme, Home, player and
/// Library layouts, background — and Visual Studio. Each tile opens the full gallery. Drawn in the
/// app's theme like every other sheet.
struct AppearanceSheet: View {
    @AppStorage(LiquidBar.key) private var liquidBar = false
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(PlayerController.self) private var player
    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            NowPlayingPalette { palette, art in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if #available(iOS 26.1, *) { liquidBarToggle }
                        packStrip
                        RetroStyleStrip()
                        LazyVGrid(columns: columns, spacing: 14) {
                            tile("Theme", appearance.theme.title, id: "themes") {
                                ThemePreview(theme: appearance.resolvedTheme)
                            } destination: { ThemeGalleryScreen() }
                            tile("Background", appearance.background.title, id: "background") {
                                BackgroundCanvas(background: appearance.background, tuning: appearance.backgroundTuning, accent: theme.accentColor,
                                                 canvas: theme.id == .system ? Color(uiColor: .systemBackground) : theme.canvasColor,
                                                 dark: colorScheme == .dark, artwork: art)
                            } destination: { BackgroundGalleryScreen() }
                            tile("Home", appearance.homeStudio.enabled ? "Home Studio" : appearance.homeStyle.title, id: "home") {
                                HomeLayoutPreview(style: appearance.homeStyle, palette: palette, art: art)
                            } destination: { HomeLayoutGalleryScreen() }
                            tile("Now Playing", appearance.playerStyle.title, id: "player") {
                                PlayerLayoutPreview(style: appearance.playerStyle, palette: palette, art: art)
                            } destination: { PlayerLayoutGalleryScreen() }
                            tile("Music Pill", appearance.miniPlayerStyle.title, id: "miniPlayer") {
                                MiniPillPreview(style: appearance.miniPlayerStyle, art: art, tint: palette.accentColor,
                                                title: player.currentSong?.title ?? "Your song", artist: player.currentSong?.artist ?? "Artist")
                            } destination: { MiniPlayerStyleScreen() }
                            tile("Fonts", fontsSummary, id: "fonts") {
                                FontTilePreview(fonts: appearance.fonts, accent: theme.accentColor, canvas: theme.canvasColor)
                            } destination: { FontStudioScreen() }
                            tile("Lyrics Style", appearance.lyrics.layout.title, id: "lyrics") {
                                LyricsStylePreview(options: appearance.lyrics, compact: true)
                            } destination: { LyricsStudioScreen() }
                            tile("Lock Screen", appearance.lockScreen.style.title, id: "lockScreen") {
                                LockScreenStylePreview(style: appearance.lockScreen.style, cover: LockScreenPreviewCover.current(player), compact: true)
                            } destination: { LockScreenStudioScreen() }
                            tile("Terminal Studio", appearance.terminal.phosphor.title, id: "terminal") {
                                ZStack {
                                    TerminalKit.current(.matrix).screen
                                    Text(">_").font(.system(size: 40, weight: .bold, design: .monospaced))
                                        .foregroundStyle(TerminalKit.current(.matrix).ink)
                                }
                            } destination: { TerminalStudioScreen() }
                            tile("Visual Studio", "Tune everything", id: "studio") {
                                ZStack {
                                    LinearGradient(colors: [theme.accentColor.opacity(0.55), theme.canvasColor], startPoint: .topLeading, endPoint: .bottomTrailing)
                                    Image(systemName: "wand.and.stars").font(.system(size: 34, weight: .light)).foregroundStyle(.white)
                                }
                            } destination: { VisualStudioScreen() }
                        }
                        .padding(.horizontal, Space.inset)
                    }
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle("Appearance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .accessibilityIdentifier("sheet.appearance")
    }

    /// "Rounded · Editorial titles", or just the one face when both are the same.
    private var fontsSummary: String {
        let f = appearance.fonts
        return f.ui == f.titles ? f.ui.title : "\(f.ui.title) · \(f.titles.title) titles"
    }

    /// The tab bar's two forms (as the Android app's Liquid Glass switch).
    private var liquidBarToggle: some View {
        Toggle(isOn: $liquidBar) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Liquid Glass bar").font(.inter(15, .medium, relativeTo: .subheadline))
                Text("Shrinks while you scroll, with the player in the middle. Off keeps all four tabs.")
                    .font(.inter(12, .regular, relativeTo: .caption))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, Space.inset)
        .accessibilityIdentifier("appearance.liquidBar")
    }

    private var packStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Experience Packs").font(.inter(15, .medium, relativeTo: .subheadline)).padding(.horizontal, Space.inset)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    RandomPackCard().frame(width: 132)
                    ForEach(ExperiencePack.pickerOrder) { pack in
                        ExperiencePackCard(pack: pack, selected: pack.matches(appearance)) {
                            withAnimation(Motion.palette) { pack.apply(to: appearance) }
                        }
                        .frame(width: 132)
                    }
                }
                .padding(.horizontal, Space.inset)
            }
        }
    }

    private func tile<Preview: View, Destination: View>(_ title: String, _ value: String, id: String,
                                                        @ViewBuilder preview: () -> Preview,
                                                        @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink(destination: destination) {
            VStack(alignment: .leading, spacing: 6) {
                preview()
                    .frame(height: 150)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5)
                    }
                    .allowsHitTesting(false)
                Text(title).font(.inter(15, .medium, relativeTo: .subheadline)).foregroundStyle(.primary)
                Text(value).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1)
            }
            // The whole tile opens its gallery: the preview doesn't take touches itself
            // (allowsHitTesting(false)), so without this only the text under it did.
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("appearanceSheet.\(id)")
    }
}

/// The Fonts tile: the interface face as a large "Aa" and a song title set in the title face.
private struct FontTilePreview: View {
    let fonts: FontOptions
    let accent: Color
    let canvas: Color

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [accent.opacity(0.35), canvas], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(alignment: .leading, spacing: 4) {
                Text("Aa")
                    .font(fonts.ui.font(size: 54, weight: .bold))
                    .foregroundStyle(.white)
                Text("Midnight City")
                    .font(fonts.titles.font(size: 17 * fonts.titleScale, weight: fonts.titleWeight))
                    .keepsTitleFace(fonts)
                    .foregroundStyle(.white)
                Text(fonts.ui.faceName)
                    .font(.inter(11, .regular, relativeTo: .caption2)).foregroundStyle(.white.opacity(0.6))
            }
            .lineLimit(1)
            .padding(14)
        }
    }
}

/// The round palette button in Home's bar: opens ``AppearanceSheet``.
struct AppearanceButton: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        Button {
            router.present(.appearance)
        } label: {
            Image(systemName: "paintpalette")
        }
        .accessibilityLabel("Appearance")
        .accessibilityIdentifier("home.appearance")
    }
}


/// A small stand-in for the music pill in each of its styles, on the live song, for the Appearance sheet's tile.
private struct MiniPillPreview: View {
    let style: MiniPlayerStyle
    let art: String?
    let tint: Color
    let title: String
    let artist: String

    private var mono: Bool { [.promptLine, .segmentBar, .statusLine, .titleBar].contains(style) }
    private var ink: Color {
        switch style {
        case .promptLine: .green
        case .segmentBar: Color(red: 1, green: 0.72, blue: 0.2)
        case .artworkTinted: .white
        default: .primary
        }
    }

    var body: some View {
        ZStack {
            Color.primary.opacity(0.06)
            pill.padding(.horizontal, style == .edgeToEdge ? 0 : 12)
        }
    }

    @ViewBuilder
    private var pill: some View {
        let content = HStack(spacing: 8) {
            if style != .statusLine {
                ArtworkImage(art, pixels: ArtworkSize.row, cornerRadius: style == .discPill ? 18 : 6)
                    .frame(width: 30, height: 30)
                    .clipShape(style == .discPill ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 6, style: .continuous)))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(style == .promptLine ? "> " + title : title).lineLimit(1)
                    .font(mono ? .system(size: 11, weight: .semibold, design: .monospaced) : .inter(11, .semibold, relativeTo: .caption))
                if style != .capsule, style != .statusLine {
                    Text(artist).lineLimit(1).font(.system(size: 9)).opacity(0.65)
                }
            }
            Spacer(minLength: 4)
            if style == .segmentBar {
                HStack(spacing: 2) { ForEach(0..<6, id: \.self) { Rectangle().frame(width: 5, height: 8).opacity($0 < 3 ? 1 : 0.3) } }
            }
            Image(systemName: "play.fill").font(.system(size: 11))
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        switch style {
        case .edgeToEdge:
            content.background(Color.primary.opacity(0.14))
        case .artworkTinted:
            content.background(Capsule().fill(tint))
        case .capsule, .discPill, .stickerBar:
            content.background(Capsule().fill(.ultraThinMaterial)).frame(maxWidth: style == .capsule ? 150 : .infinity)
        case .titleBar:
            content.background(Rectangle().fill(Color.black)).overlay(Rectangle().strokeBorder(ink.opacity(0.6), lineWidth: 1))
        case .promptLine, .segmentBar, .statusLine:
            content.background(Rectangle().fill(Color.black.opacity(0.85))).overlay(Rectangle().strokeBorder(ink.opacity(0.5), lineWidth: 1))
        case .liquidGlass:
            content.background(Capsule().fill(.ultraThinMaterial)).overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 0.5))
        }
    }
}

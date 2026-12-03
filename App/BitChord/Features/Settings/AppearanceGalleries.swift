import BitChordCore
import SwiftUI
import Theming

// The appearance hub and its galleries: themes, Home, Now Playing and Library layouts and the
// visual presets, each with a live preview drawn from the real components and the artwork of what
// is playing. Choosing applies at once and is saved (AppearanceStore); nothing here touches
// playback, accounts or the network.

/// Settings → Appearance.
struct AppearanceHubScreen: View {
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        List {
            Section {
                BrandHeader().listRowBackground(Color.clear)
            }
            Section {
                link("Visual Studio", appearance.experience?.title ?? "Everything in one place", "wand.and.stars", "appearance.studio") { VisualStudioScreen() }
                link("Experience Packs", ExperiencePack.allCases.first { $0.matches(appearance) }?.title ?? "None", "square.stack.3d.up", "appearance.packs") { ExperiencePackGalleryScreen() }
            }
            Section("Galleries") {
                link("Background", appearance.background.title, appearance.background.symbol, "appearance.background") { BackgroundGalleryScreen() }
                link("Themes", "\(appearance.theme.title)", "paintpalette", "appearance.themes") { ThemeGalleryScreen() }
                link("Home layout", appearance.homeStyle.title, appearance.homeStyle.symbol, "appearance.home") { HomeLayoutGalleryScreen() }
                link("Now Playing layout", appearance.playerStyle.title, appearance.playerStyle.symbol, "appearance.player") { PlayerLayoutGalleryScreen() }
                link("Library layout", appearance.libraryAppearance.title, appearance.libraryAppearance.symbol, "appearance.library") { LibraryLayoutGalleryScreen() }
                link("Visual presets", appearance.visualPreset.title, "sparkles", "appearance.presets") { VisualPresetGalleryScreen() }
            }
            Section {
                Toggle("Layout colours", isOn: $appearance.layoutColors.animation(Motion.expand))
                    .accessibilityIdentifier("appearance.layoutColors")
            } footer: {
                Text("Off: every Home and Library layout draws in your theme. On: the layouts designed dark or light (Cinematic, Editorial Bento and others) use their own colours on their own screen.")
            }
            Section {
                Toggle("Living Cover", isOn: $appearance.livingCover)
                Toggle("Living Lyrics", isOn: $appearance.livingLyrics)
                Toggle("Adaptive artwork backgrounds", isOn: $appearance.adaptiveBackgrounds)
            } header: {
                Text("Living visuals")
            } footer: {
                Text("Living Cover and the visual presets are generated motion, labelled where they show. Living Lyrics follows the lyrics' own timings. Nothing here analyses the audio.")
            }
            Section("Motion and glass") {
                Picker("Motion", selection: $appearance.motionIntensity) {
                    ForEach(MotionIntensity.allCases) { Text($0.title).tag($0) }
                }
                Picker("Liquid Glass", selection: $appearance.glassIntensity) {
                    ForEach(GlassIntensity.allCases) { Text($0.title).tag($0) }
                }
                Picker("Render quality", selection: $appearance.renderQuality) {
                    ForEach(RenderQuality.allCases) { Text($0.title).tag($0) }
                }
            }
            Section {
                Button("Reset appearance", role: .destructive) {
                    withAnimation(Motion.expand) { appearance.reset() }
                }
                .accessibilityIdentifier("appearance.reset")
            } footer: {
                Text("Resets only these choices. Reduce Motion in iOS Settings always wins over Motion.")
            }
        }
        .navigationTitle("Appearance")
        .themedCanvas()
        .accessibilityIdentifier("screen.appearance")
        #if DEBUG
        .navigationDestination(isPresented: $debugGallery) {
            switch RedesignDebugLaunch.gallery {
            case "themes": ThemeGalleryScreen()
            case "homeGallery": HomeLayoutGalleryScreen()
            case "playerGallery": PlayerLayoutGalleryScreen()
            case "libraryGallery": LibraryLayoutGalleryScreen()
            case "backgrounds": BackgroundGalleryScreen()
            case "packs": ExperiencePackGalleryScreen()
            case "studio": VisualStudioScreen()
            default: VisualPresetGalleryScreen()
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(600))
            debugGallery = RedesignDebugLaunch.gallery != nil
        }
        #endif
    }

    #if DEBUG
    @State private var debugGallery = false
    #endif

    private func link<Destination: View>(_ title: String, _ value: String, _ symbol: String, _ id: String,
                                         @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink(destination: destination) {
            LabeledContent {
                Text(value)
            } label: {
                Label(title, systemImage: symbol)
            }
        }
        .accessibilityIdentifier(id)
    }
}

// MARK: - Shared gallery pieces

/// The artwork palette of what is playing (or the theme's own), for the live previews.
struct NowPlayingPalette<Content: View>: View {
    @Environment(PlayerController.self) private var player
    @ViewBuilder let content: (ArtworkPalette, String?) -> Content

    var body: some View {
        let art = player.currentSong?.thumbnailUrl
        ArtworkPaletteReader(artwork: art, artPixels: ArtworkSize.row) { palette in content(palette, art) }
    }
}

/// A gallery tile: the live preview, its name and line, and a tick when chosen.
struct GalleryTile<Preview: View>: View {
    let title: String
    let summary: String
    let selected: Bool
    var badge: String?
    let action: () -> Void
    @ViewBuilder let preview: Preview
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                preview
                    .frame(maxWidth: .infinity)
                    .aspectRatio(0.62, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(selected ? theme.accentColor : Color.primary.opacity(0.1), lineWidth: selected ? 3 : 0.5)
                    }
                    .overlay(alignment: .topTrailing) {
                        if selected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.white, theme.accentColor)
                                .padding(8)
                        }
                    }
                    .overlay(alignment: .bottomLeading) {
                        if let badge { SourceBadge(label: badge).scaleEffect(0.85, anchor: .bottomLeading).padding(8) }
                    }
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                Text(summary).font(.caption).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

let galleryColumns = [GridItem(.adaptive(minimum: 150), spacing: 14, alignment: .top)]

/// A mini artwork for the previews: the playing cover, or a gradient in the palette.
struct GalleryArt: View {
    let art: String?
    let palette: ArtworkPalette

    var body: some View {
        if let art {
            ArtworkImage(art, pixels: ArtworkSize.row, cornerRadius: 0)
        } else {
            LinearGradient(colors: [RGB(palette.accent).color, RGB(palette.background).color], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

// MARK: - Themes

struct ThemeGalleryScreen: View {
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ScrollView {
            LazyVGrid(columns: galleryColumns, spacing: 18) {
                ForEach(ThemeID.allCases) { id in
                    let theme = AppearanceTheme.resolve(id, systemIsDark: scheme == .dark, customAccent: appearance.customAccent)
                    GalleryTile(title: id.title, summary: summary(id), selected: appearance.theme == id) {
                        withAnimation(Motion.palette) { appearance.theme = id }
                    } preview: {
                        ThemePreview(theme: theme)
                    }
                    .accessibilityIdentifier("theme.\(id.rawValue)")
                }
            }
            .padding(Space.inset)
            if appearance.theme == .custom {
                ColorPicker("Custom accent", selection: Binding(
                    get: { appearance.customAccent.color },
                    set: { color in
                        let ui = UIColor(color)
                        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
                        appearance.customAccent = RGB(r: Double(r), g: Double(g), b: Double(b))
                    }
                ), supportsOpacity: false)
                .padding(.horizontal, Space.inset)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("Themes")
        .themedCanvas()
        .accessibilityIdentifier("screen.themeGallery")
    }

    private func summary(_ id: ThemeID) -> String {
        switch id {
        case .system: "Follows the Theme setting: light or dark with the device."
        case .adaptive: "Dark, tinted by the artwork of what is playing."
        case .custom: "Dark, in an accent you choose."
        case .oled: "True black. Easiest on OLED and battery."
        default: AppearanceTheme.resolve(id, systemIsDark: true).isDark ? "A dark theme." : "A light theme."
        }
    }
}

/// A miniature screen in a theme: canvas, a card, rows and the accent.
private struct ThemePreview: View {
    let theme: AppearanceTheme

    var body: some View {
        let ink: Color = theme.isDark ? .white : .black
        ZStack(alignment: .topLeading) {
            theme.canvasColor
            VStack(alignment: .leading, spacing: 8) {
                Capsule().fill(ink.opacity(0.85)).frame(width: 60, height: 9)
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(theme.elevatedColor)
                    .frame(height: 70)
                    .overlay(alignment: .bottomLeading) {
                        Capsule().fill(theme.accentColor).frame(width: 46, height: 14).padding(10)
                    }
                ForEach(0..<3, id: \.self) { i in
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 5).fill(theme.accentColor.opacity(0.35 + Double(i) * 0.2)).frame(width: 26, height: 26)
                        VStack(alignment: .leading, spacing: 4) {
                            Capsule().fill(ink.opacity(0.7)).frame(width: 64, height: 6)
                            Capsule().fill(ink.opacity(0.35)).frame(width: 40, height: 5)
                        }
                    }
                }
                Spacer(minLength: 0)
                HStack {
                    Spacer()
                    Circle().fill(theme.accentColor).frame(width: 26, height: 26)
                        .overlay(Image(systemName: "play.fill").font(.system(size: 10)).foregroundStyle(theme.isDark ? .black : .white))
                    Spacer()
                }
            }
            .padding(12)
        }
    }
}

// MARK: - Home layouts

struct HomeLayoutGalleryScreen: View {
    @Bindable private var appearance = AppearanceStore.shared

    var body: some View {
        NowPlayingPalette { palette, art in
            ScrollView {
                LazyVGrid(columns: galleryColumns, spacing: 18) {
                    ForEach(HomeStyle.allCases) { style in
                        GalleryTile(title: style.title, summary: style.summary, selected: appearance.homeStyle == style,
                                    badge: style.hasGeneratedMotion ? "Generated motion" : nil) {
                            withAnimation(Motion.expand) { appearance.homeStyle = style }
                        } preview: {
                            HomeLayoutPreview(style: style, palette: palette, art: art)
                        }
                        .accessibilityIdentifier("homeLayout.\(style.rawValue)")
                    }
                }
                .padding(Space.inset)
            }
        }
        .navigationTitle("Home layout")
        .themedCanvas()
        .accessibilityIdentifier("screen.homeGallery")
    }
}

/// A miniature Home in a layout: its canvas, its hero's shape and a shelf.
private struct HomeLayoutPreview: View {
    let style: HomeStyle
    let palette: ArtworkPalette
    let art: String?
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var windowScheme

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            ZStack(alignment: .top) {
                HomeStyleBackdrop(style: style, heroArt: art)
                VStack(alignment: .leading, spacing: 8) {
                    if style == .editorialBento || style == .modernLuxury {
                        Text("Listen Now").font(.system(size: 15, weight: .bold, design: .serif))
                    } else {
                        Text("Listen Now").font(.system(size: 15, weight: .heavy))
                    }
                    hero(w - 20)
                    HStack(spacing: 6) {
                        ForEach(0..<3, id: \.self) { _ in
                            GalleryArt(art: art, palette: palette)
                                .frame(width: (w - 32) / 3, height: (w - 32) / 3)
                                .clipShape(card)
                        }
                    }
                }
                .padding(10)
            }
            .environment(\.colorScheme, style.scheme ?? windowScheme)
            .foregroundStyle(.primary)
        }
    }

    private var card: AnyShape {
        switch style {
        case .modernLuxury, .mosaicFlow: AnyShape(Rectangle())
        case .signature: AnyShape(UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 4, bottomTrailingRadius: 4, topTrailingRadius: 20))
        default: AnyShape(RoundedRectangle(cornerRadius: 6))
        }
    }

    @ViewBuilder
    private func hero(_ w: CGFloat) -> some View {
        switch style {
        case .signature:
            GalleryArt(art: art, palette: palette)
                .frame(width: w * 0.7, height: w * 0.8)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: w * 0.35, bottomLeadingRadius: 8, bottomTrailingRadius: 8, topTrailingRadius: w * 0.35))
                .shadow(color: theme.accentColor.opacity(0.5), radius: 10)
                .frame(maxWidth: .infinity)
        case .cinematic:
            GalleryArt(art: art, palette: palette).frame(width: w + 20, height: w * 0.9).offset(x: -10)
                .mask(LinearGradient(colors: [.black, .clear], startPoint: .center, endPoint: .bottom))
        case .mosaicFlow, .editorialBento:
            HStack(spacing: 3) {
                GalleryArt(art: art, palette: palette).frame(width: w * 0.62, height: w * 0.62)
                VStack(spacing: 3) {
                    GalleryArt(art: art, palette: palette).frame(width: w * 0.38 - 3, height: w * 0.31 - 1.5)
                    GalleryArt(art: art, palette: palette).frame(width: w * 0.38 - 3, height: w * 0.31 - 1.5)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: style == .mosaicFlow ? 0 : 4))
        case .futureGlass, .auroraGlass:
            GalleryArt(art: art, palette: palette).frame(width: w - 10, height: w * 0.6)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .padding(5)
                .glassSurface(in: RoundedRectangle(cornerRadius: 14))
        case .modernLuxury:
            GalleryArt(art: art, palette: palette).frame(width: w, height: w * 0.75)
                .overlay(Rectangle().strokeBorder(Color.white.opacity(0.4), lineWidth: 0.5))
        case .nativeElegance:
            GalleryArt(art: art, palette: palette).frame(width: w * 0.8, height: w * 0.7)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(alignment: .bottomLeading) { Capsule().fill(.white).frame(width: 40, height: 6).padding(8) }
        default:
            ExperienceMiniHero(style: style, art: art, palette: palette, w: w)
        }
    }
}

// MARK: - Now Playing layouts

struct PlayerLayoutGalleryScreen: View {
    @Bindable private var appearance = AppearanceStore.shared

    var body: some View {
        NowPlayingPalette { palette, art in
            ScrollView {
                LazyVGrid(columns: galleryColumns, spacing: 18) {
                    ForEach(PlayerStyle.allCases) { style in
                        GalleryTile(title: style.title, summary: style.summary, selected: appearance.playerStyle == style,
                                    badge: style.hasGeneratedMotion ? "Generated motion" : nil) {
                            withAnimation(Motion.expand) { appearance.playerStyle = style }
                        } preview: {
                            PlayerLayoutPreview(style: style, preset: appearance.visualPreset, palette: palette, art: art)
                        }
                        .accessibilityIdentifier("playerLayout.\(style.rawValue)")
                    }
                }
                .padding(Space.inset)
            }
        }
        .navigationTitle("Now Playing layout")
        .themedCanvas()
        .accessibilityIdentifier("screen.playerGallery")
    }
}

/// A miniature player in a layout, using the player's own backdrop, sleeve styling and surfaces.
private struct PlayerLayoutPreview: View {
    let style: PlayerStyle
    let preset: VisualPreset
    let palette: ArtworkPalette
    let art: String?
    @Environment(PlayerController.self) private var player

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let side = (style.forcesFullBleed ? w : w - 28) * style.sleeveScale
            ZStack(alignment: .top) {
                LinearGradient(colors: [RGB(palette.background).color, .black], startPoint: .top, endPoint: .bottom)
                if style.usesVisualEngine {
                    VisualPresetView(preset: preset, palette: palette, isPlaying: player.isPlaying, position: { player.position })
                }
                if style == .minimal { Color.black }
                VStack(spacing: 8) {
                    GalleryArt(art: art, palette: palette)
                        .frame(width: side, height: style.forcesFullBleed ? side * 1.05 : side)
                        .modifier(SleeveStyling(style: style, isPlaying: player.isPlaying, livingCover: AppearanceStore.shared.livingCover))
                        .clipShape(RoundedRectangle(cornerRadius: style.sleeveCorner(side: side) * (style.sleeveCorner(side: side) >= side / 2 ? 1 : 0.6), style: .continuous))
                        .background { PlayerSleeveDecoration(style: style, side: side, accent: RGB(palette.accent).color).scaleEffect(0.95) }
                        .padding(.top, style.forcesFullBleed ? 0 : 18)
                    VStack(alignment: .leading, spacing: 4) {
                        Capsule().fill(.white.opacity(0.9)).frame(width: 70, height: 7)
                        Capsule().fill(.white.opacity(0.5)).frame(width: 46, height: 6)
                        if style == .waveform {
                            GeneratedWaveform(seed: art ?? "preview", progress: 0.4, tint: .white).frame(height: 18)
                        }
                        Capsule().fill(.white.opacity(0.3)).frame(height: 3).padding(.top, 4)
                        HStack(spacing: 18) {
                            Image(systemName: "backward.fill")
                            Image(systemName: "play.fill").font(.system(size: 16))
                            Image(systemName: "forward.fill")
                        }
                        .font(.system(size: 11))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                    }
                    .padding(style.deckOnGlass ? 8 : 0)
                    .modifier(PreviewDeckSurface(onGlass: style.deckOnGlass))
                    .padding(.horizontal, 12)
                }
            }
        }
        .environment(\.colorScheme, .dark)
    }
}

struct PreviewDeckSurface: ViewModifier {
    let onGlass: Bool
    func body(content: Content) -> some View {
        if onGlass { content.glassSurface(in: RoundedRectangle(cornerRadius: 12, style: .continuous)) } else { content }
    }
}

// MARK: - Library layouts

struct LibraryLayoutGalleryScreen: View {
    @Bindable private var appearance = AppearanceStore.shared

    var body: some View {
        NowPlayingPalette { palette, art in
            ScrollView {
                LazyVGrid(columns: galleryColumns, spacing: 18) {
                    ForEach(LibraryAppearance.allCases) { layout in
                        GalleryTile(title: layout.title, summary: layout.summary, selected: appearance.libraryAppearance == layout,
                                    badge: layout == .auroraGlass || layout == .liquidGlass ? "Generated motion" : nil) {
                            withAnimation(Motion.expand) { appearance.libraryAppearance = layout }
                        } preview: {
                            LibraryLayoutPreview(layout: layout, palette: palette, art: art)
                        }
                        .accessibilityIdentifier("libraryLayout.\(layout.rawValue)")
                    }
                }
                .padding(Space.inset)
            }
        }
        .navigationTitle("Library layout")
        .themedCanvas()
        .accessibilityIdentifier("screen.libraryGallery")
    }
}

private struct LibraryLayoutPreview: View {
    let layout: LibraryAppearance
    let palette: ArtworkPalette
    let art: String?
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var windowScheme

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            ZStack(alignment: .topLeading) {
                switch layout {
                case .standard, .index: Color(uiColor: .systemBackground)
                case .auroraGlass:
                    LivingAurora(colors: [theme.accentColor, RGB(hex: 0x7C3AED).color, RGB(hex: 0x0EA5E9).color], base: RGB(hex: 0x050814).color, energy: 0.6)
                case .mosaicFlow, .liquidGlass, .posterWall: RGB(hex: 0x050505).color
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Library").font(.system(size: 15, weight: .heavy))
                    if layout == .index {
                        ForEach(0..<6, id: \.self) { i in
                            HStack(spacing: 6) {
                                Text("0\(i + 1)").font(.system(size: 8, design: .monospaced)).foregroundStyle(.secondary)
                                GalleryArt(art: art, palette: palette).frame(width: 18, height: 18).clipShape(RoundedRectangle(cornerRadius: 3))
                                Capsule().fill(Color.primary.opacity(0.6)).frame(width: 50, height: 5)
                            }
                        }
                    } else if layout == .posterWall {
                        ForEach(0..<2, id: \.self) { _ in
                            Capsule().fill(Color.primary.opacity(0.7)).frame(width: 50, height: 7)
                            HStack(spacing: 5) {
                                ForEach(0..<3, id: \.self) { _ in
                                    GalleryArt(art: art, palette: palette).frame(width: (w - 30) / 3, height: (w - 30) / 2).clipShape(RoundedRectangle(cornerRadius: 3))
                                }
                            }
                        }
                    } else if layout == .mosaicFlow {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
                            ForEach(0..<9, id: \.self) { _ in GalleryArt(art: art, palette: palette).aspectRatio(1, contentMode: .fill).clipped() }
                        }
                    } else {
                        ForEach(0..<2, id: \.self) { _ in
                            Capsule().fill(Color.primary.opacity(0.7)).frame(width: 50, height: 7)
                            HStack(spacing: 6) {
                                ForEach(0..<2, id: \.self) { _ in
                                    GalleryArt(art: art, palette: palette)
                                        .frame(width: (w - 40) / 2 - (layout == .auroraGlass ? 8 : 0), height: (w - 40) / 2 - (layout == .auroraGlass ? 8 : 0))
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        .padding(layout == .auroraGlass || layout == .liquidGlass ? 4 : 0)
                                        .modifier(PreviewDeckSurface(onGlass: layout == .auroraGlass || layout == .liquidGlass))
                                        .liquidSheen(in: RoundedRectangle(cornerRadius: 12), strength: layout == .liquidGlass ? 0.8 : 0)
                                }
                            }
                        }
                    }
                }
                .padding(10)
            }
            .environment(\.colorScheme, layout.scheme ?? windowScheme)
            .foregroundStyle(.primary)
        }
    }
}

// MARK: - Visual presets

struct VisualPresetGalleryScreen: View {
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(PlayerController.self) private var player

    var body: some View {
        NowPlayingPalette { palette, _ in
            ScrollView {
                Text("Every preset is generated from the artwork's colours. None is an official video, and none analyses the audio: Audio Pulse follows the playback clock.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, Space.inset)
                    .padding(.top, 8)
                LazyVGrid(columns: galleryColumns, spacing: 18) {
                    ForEach(VisualPreset.allCases) { preset in
                        GalleryTile(title: preset.title, summary: preset.summary, selected: appearance.visualPreset == preset,
                                    badge: "Generated motion") {
                            withAnimation(Motion.expand) { appearance.visualPreset = preset }
                        } preview: {
                            VisualPresetView(preset: preset, palette: palette, image: nil, isPlaying: player.isPlaying, position: { player.position })
                        }
                        .accessibilityIdentifier("preset.\(preset.rawValue)")
                    }
                }
                .padding(Space.inset)
            }
        }
        .navigationTitle("Visual presets")
        .themedCanvas()
        .accessibilityIdentifier("screen.presetGallery")
    }
}

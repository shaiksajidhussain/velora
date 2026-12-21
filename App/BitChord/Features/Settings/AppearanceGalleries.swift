import BitChordCore
import SwiftUI
import Theming

// The appearance hub and its galleries: themes, backgrounds, and the Home, Now Playing and Library
// layouts, each with a live preview drawn from the real components and the artwork of what
// is playing. Choosing applies at once and is saved (AppearanceStore); nothing here touches
// playback, accounts or the network.

/// Settings → Appearance.
struct AppearanceHubScreen: View {
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(\.appearanceTheme) private var theme
    @AppStorage(HomeAnimKeys.enabled) private var scrollAnimations = true

    var body: some View {
        List {
            Section {
                BrandHeader().listRowBackground(Color.clear)
            }
            Section {
                link("Visual Studio", appearance.experience?.title ?? "Everything in one place", "wand.and.stars", "appearance.studio") { VisualStudioScreen() }
            }
            Section("Colour") {
                link("Themes", appearance.theme == .studio ? (appearance.customTheme?.name ?? "My Theme") : appearance.theme.title,
                     "paintpalette", "appearance.themes") { ThemeGalleryScreen() }
                link("Custom Theme Studio", appearance.customThemes.isEmpty ? "Make your own" : "\(appearance.customThemes.count) saved",
                     "swatchpalette", "appearance.themeStudio") { ThemeStudioScreen() }
                link("Backgrounds", appearance.background.title, appearance.background.symbol, "appearance.background") { BackgroundGalleryScreen() }
            }
            Section("Layouts") {
                link("Home Layouts", appearance.homeStyle.title, appearance.homeStyle.symbol, "appearance.home") { HomeLayoutGalleryScreen() }
                link("Library Layouts", appearance.libraryAppearance.title, appearance.libraryAppearance.symbol, "appearance.library") { LibraryLayoutGalleryScreen() }
                link("Player Layouts", appearance.playerStyle.title, appearance.playerStyle.symbol, "appearance.player") { PlayerLayoutGalleryScreen() }
            }
            Section("Player") {
                link("Progress Bar Studio", appearance.progress.style.title, "slider.horizontal.below.rectangle", "appearance.progress") { ProgressStudioScreen() }
                link("Player Controls", appearance.controlStyle.title, "playpause", "appearance.controls") { PlayerControlsScreen() }
                link("Mini Player", appearance.miniPlayerStyle.title, "rectangle.bottomhalf.filled", "appearance.mini") { MiniPlayerStyleScreen() }
            }
            Section("Terminal") {
                link("Terminal Studio", appearance.terminal.phosphor.title, "terminal", "appearance.terminal") { TerminalStudioScreen() }
            }
            Section("Type and lyrics") {
                link("Font Studio", appearance.fonts.ui.title, "textformat", "appearance.fonts") { FontStudioScreen() }
                link("Lyrics Style Studio", appearance.lyrics.layout.title, appearance.lyrics.layout.symbol, "appearance.lyrics") { LyricsStudioScreen() }
            }
            Section("Lock screen") {
                link("Lock Screen Studio", appearance.lockScreen.style.title, appearance.lockScreen.style.symbol, "appearance.lockScreen") { LockScreenStudioScreen() }
            }
            Section {
                link("Experience Packs", packTitle, "square.stack.3d.up", "appearance.packs") { ExperiencePackGalleryScreen() }
                link("Day, Night and Power", appearance.schedule.enabled ? "Scheduled" : (appearance.lowPowerOLED ? "Low Power OLED" : "Off"),
                     "circle.lefthalf.filled", "appearance.schedule") { ThemeScheduleScreen() }
            }
            Section {
                Toggle("Layout colours", isOn: $appearance.layoutColors.animation(Motion.expand))
                    .accessibilityIdentifier("appearance.layoutColors")
            } footer: {
                Text("Off: every Home and Library layout draws in your theme. On: the layouts designed dark or light (Cinematic and Mosaic Flow) use their own colours on their own screen.")
            }
            Section {
                Toggle("Living Lyrics", isOn: $appearance.livingLyrics)
                Toggle("Adaptive artwork backgrounds", isOn: $appearance.adaptiveBackgrounds)
            } header: {
                Text("Artwork and lyrics")
            } footer: {
                Text("Living Lyrics lights the line being sung, from the lyrics' own timings. Adaptive backgrounds take their colours from the cover. Nothing here analyses the audio.")
            }
            Section {
                Toggle("Motion Objects", isOn: $appearance.motionObjects.animation(Motion.expand))
                    .accessibilityIdentifier("appearance.motionObjects")
            } footer: {
                Text("Small animated line illustrations in Home cards, headings, mixes, Radio and your listening summary. They are drawn in your theme's colours, move only while on screen, and stand still with Reduce Motion or Low Power Mode.")
            }
            Section {
                Toggle("Scroll animations", isOn: $scrollAnimations)
                    .accessibilityIdentifier("appearance.scrollAnimations")
            } footer: {
                Text("How Home's sections and rows ease in as you scroll. Off, they stay still. Reduce Motion and Low Power Mode also turn them off.")
            }
            Section("Motion and glass") {
                Picker("Motion", selection: $appearance.motionIntensity) {
                    ForEach(MotionIntensity.allCases) { Text($0.title).tag($0) }
                }
                Picker("Liquid Glass", selection: $appearance.glassIntensity) {
                    ForEach(GlassIntensity.allCases) { Text($0.title).tag($0) }
                }
            }
            Section {
                Menu {
                    Button("Themes and schedule") { withAnimation(Motion.expand) { appearance.resetThemes() } }
                    Button("Backgrounds") { withAnimation(Motion.expand) { appearance.resetBackgrounds() } }
                    Button("Home and Library layouts") {
                        withAnimation(Motion.expand) {
                            appearance.homeStyle = .default
                            appearance.libraryAppearance = .standard
                            appearance.layoutColors = false
                        }
                    }
                    Button("Player layout") { withAnimation(Motion.expand) { appearance.resetPlayerLayouts() } }
                    Button("Progress bar") { appearance.resetProgress() }
                    Button("Controls and artwork") { appearance.resetControls() }
                    Button("Mini player") { appearance.miniPlayerStyle = .default }
                    Button("Fonts") { appearance.resetFonts() }
                    Button("Lyrics style") { appearance.resetLyrics() }
                } label: {
                    Label("Reset a category", systemImage: "arrow.uturn.backward")
                }
                .accessibilityIdentifier("appearance.resetCategory")
                Button("Reset all appearance", role: .destructive) {
                    withAnimation(Motion.expand) { appearance.reset() }
                }
                .accessibilityIdentifier("appearance.reset")
            } footer: {
                Text("Resets only these choices; your saved themes and packs stay. Reduce Motion in iOS Settings always wins over Motion.")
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
            case "themeStudio": ThemeStudioScreen()
            case "progress": ProgressStudioScreen()
            case "controls": PlayerControlsScreen()
            case "mini": MiniPlayerStyleScreen()
            case "terminal": TerminalStudioScreen()
            case "schedule": ThemeScheduleScreen()
            case "fonts": FontStudioScreen()
            case "lyrics": LyricsStudioScreen()
            case "lockScreen": LockScreenStudioScreen()
            default: ThemeGalleryScreen()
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

    private var packTitle: String {
        if let pack = appearance.customPacks.first(where: { $0.id == appearance.customPackID }), pack.matches(appearance) { return pack.name }
        return ExperiencePack.allCases.first { $0.matches(appearance) }?.title ?? "None"
    }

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
                Text(title).font(.inter(15, .medium, relativeTo: .subheadline)).foregroundStyle(.primary)
                Text(summary).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(3, reservesSpace: true)
            }
            // The whole tile chooses: the layout previews don't take touches themselves
            // (allowsHitTesting(false)), so without this only the text under them did.
            .contentShape(Rectangle())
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
                ForEach(ThemeID.builtIn) { id in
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
            NavigationLink { ThemeStudioScreen() } label: {
                Label(appearance.customThemes.isEmpty ? "Make your own theme" : "My themes (\(appearance.customThemes.count))", systemImage: "swatchpalette")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .themedCard()
            }
            .buttonStyle(.plain)
            .padding(.horizontal, Space.inset)
            .padding(.bottom, 16)
            .accessibilityIdentifier("themes.studio")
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
struct ThemePreview: View {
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
                NavigationLink { HomeStudioScreen() } label: { HomeStudioBanner(on: appearance.homeStudio.enabled) }
                    .buttonStyle(.plain)
                    .padding(.horizontal, Space.inset)
                    .padding(.top, 8)
                    .accessibilityIdentifier("homeLayout.studio")
                LazyVGrid(columns: galleryColumns, spacing: 18) {
                    // The terminal layouts are chosen from Retro Styles, so they aren't listed twice.
                    ForEach(HomeStyle.pickerOrder) { style in
                        GalleryTile(title: style.title, summary: style.summary, selected: !appearance.homeStudio.enabled && appearance.homeStyle == style) {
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

// MARK: - Now Playing layouts

struct PlayerLayoutGalleryScreen: View {
    @Bindable private var appearance = AppearanceStore.shared

    var body: some View {
        NowPlayingPalette { palette, art in
            ScrollView {
                LazyVGrid(columns: galleryColumns, spacing: 18) {
                    ForEach(PlayerStyle.pickerOrder) { style in
                        GalleryTile(title: style.title, summary: style.summary, selected: appearance.playerStyle == style) {
                            withAnimation(Motion.expand) { appearance.playerStyle = style }
                        } preview: {
                            PlayerLayoutPreview(style: style, palette: palette, art: art)
                        }
                        .accessibilityIdentifier("playerLayout.\(style.rawValue)")
                    }
                }
                .padding(Space.inset)
                if appearance.playerStyle == .vinyl {
                    Toggle("Turn the record while playing", isOn: $appearance.vinylTurns)
                        .padding(14)
                        .themedCard()
                        .padding(.horizontal, Space.inset)
                        .padding(.bottom, 24)
                        .accessibilityIdentifier("playerLayout.vinylTurns")
                }
            }
        }
        .navigationTitle("Player Layouts")
        .themedCanvas()
        .accessibilityIdentifier("screen.playerGallery")
    }
}

// MARK: - Library layouts

struct LibraryLayoutGalleryScreen: View {
    @Bindable private var appearance = AppearanceStore.shared

    var body: some View {
        NowPlayingPalette { palette, art in
            ScrollView {
                LazyVGrid(columns: galleryColumns, spacing: 18) {
                    ForEach(LibraryAppearance.pickerOrder) { layout in
                        GalleryTile(title: layout.title, summary: layout.summary, selected: appearance.libraryAppearance == layout) {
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

struct LibraryLayoutPreview: View {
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
                case .dotIndex, .cardStacks: theme.canvasColor
                case .auroraGlass:
                    LivingAurora(colors: [theme.accentColor, RGB(hex: 0x7C3AED).color, RGB(hex: 0x0EA5E9).color], base: RGB(hex: 0x050814).color)
                case .mosaicFlow, .liquidGlass, .posterWall: RGB(hex: 0x050505).color
                case .directoryTree, .sortableTable, .desktopFolders: TerminalKit.current(layout.terminalLook ?? .matrix).screen
                }
                if let line = layout.line {
                    LinePreview(line: line, page: .library, palette: palette, art: art)
                } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Library").font(.inter(15, .bold, relativeTo: .body))
                    if let look = layout.terminalLook {
                        TerminalPreview(kit: TerminalKit.current(look))
                    } else if layout == .index {
                        ForEach(0..<6, id: \.self) { i in
                            HStack(spacing: 6) {
                                Text("0\(i + 1)").font(.system(size: 8, design: .monospaced)).fontDesign(.monospaced).foregroundStyle(.secondary)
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
            }
            .environment(\.colorScheme, layout.scheme ?? windowScheme)
            .foregroundStyle(.primary)
        }
    }
}

/// The way into Home Studio, above the 34 layouts.
private struct HomeStudioBanner: View {
    let on: Bool
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "square.stack.3d.up.fill")
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(theme.accentColor.gradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("Home Studio").font(.inter(17, .medium, relativeTo: .body))
                    if on {
                        Text("ON").font(.inter(11, .semibold, relativeTo: .caption2)).padding(.horizontal, 6).padding(.vertical, 2)
                            .background(theme.accentColor, in: Capsule()).foregroundStyle(.white)
                    }
                }
                Text("Build your own Home: choose the sections, their order and the style of each.")
                    .font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(14)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(on ? theme.accentColor : Color.primary.opacity(0.1), lineWidth: on ? 2 : 0.5)
        }
        .contentShape(Rectangle())
    }
}

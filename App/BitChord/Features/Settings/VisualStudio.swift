import BitChordCore
import SwiftUI
import Theming

// Visual Studio (Phase 3.5): one place for the whole look. Experience Packs set everything at once;
// below them every part (theme, background, Home, Library and player layouts, preset) is chosen
// independently, and the background's speed, brightness and intensity are tuned live. Everything is
// saved in AppearanceStore as it changes. The motion status is reported, not assumed: Reduce Motion
// and Low Power Mode are read from the system.

struct VisualStudioScreen: View {
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(PlayerController.self) private var player

    var body: some View {
        List {
            Section {
                BackgroundCanvas(background: appearance.background, tuning: appearance.backgroundTuning, accent: theme.accentColor,
                                 canvas: theme.id == .system ? Color(uiColor: .systemBackground) : theme.canvasColor,
                                 dark: colorScheme == .dark, artwork: player.currentSong?.thumbnailUrl)
                    .frame(height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(alignment: .bottomLeading) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(appearance.background.title).font(.headline)
                            Text(motionStatus).font(.caption)
                        }
                        .padding(12)
                        .glassSurface(in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .padding(10)
                    }
                    .overlay(alignment: .topTrailing) {
                        if appearance.background.moves { GeneratedMotionBadge().padding(10) }
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                    .listRowBackground(Color.clear)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("studio.preview")
            }
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(ExperiencePack.allCases) { pack in
                            ExperiencePackCard(pack: pack, selected: pack.matches(appearance)) {
                                withAnimation(Motion.palette) { pack.apply(to: appearance) }
                            }
                            .frame(width: 150)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                NavigationLink { ExperiencePackGalleryScreen() } label: {
                    LabeledContent("All Experience Packs", value: currentPack)
                }
                .accessibilityIdentifier("studio.packs")
            } header: {
                Text("Experience Packs")
            } footer: {
                Text("A pack sets the theme, background, layouts and preset together. Change any part afterwards and the rest stays.")
            }
            Section("Independently") {
                link("Theme", appearance.theme.title, "paintpalette", "studio.theme") { ThemeGalleryScreen() }
                link("Background", appearance.background.title, appearance.background.symbol, "studio.background") { BackgroundGalleryScreen() }
                link("Home layout", appearance.homeStyle.title, appearance.homeStyle.symbol, "studio.home") { HomeLayoutGalleryScreen() }
                link("Library layout", appearance.libraryAppearance.title, appearance.libraryAppearance.symbol, "studio.library") { LibraryLayoutGalleryScreen() }
                link("Now Playing layout", appearance.playerStyle.title, appearance.playerStyle.symbol, "studio.player") { PlayerLayoutGalleryScreen() }
                link("Visual preset", appearance.visualPreset.title, "sparkles", "studio.preset") { VisualPresetGalleryScreen() }
            }
            Section {
                slider("Speed", value: $appearance.backgroundTuning.speed, range: BackgroundTuning.speedRange, id: "studio.speed") { "\(String(format: "%.2g", $0))×" }
                slider("Brightness", value: $appearance.backgroundTuning.brightness, range: BackgroundTuning.brightnessRange, id: "studio.brightness") { "\(Int(($0 * 100).rounded()))%" }
                slider("Intensity", value: $appearance.backgroundTuning.intensity, range: BackgroundTuning.intensityRange, id: "studio.intensity") { "\(Int(($0 * 100).rounded()))%" }
                Button("Reset background tuning") { withAnimation { appearance.backgroundTuning = BackgroundTuning() } }
                    .disabled(appearance.backgroundTuning == BackgroundTuning())
            } header: {
                Text("Background motion")
            } footer: {
                Text("Moving backgrounds are generated from the clock and your theme's colours (Artwork Fusion: the playing cover). None of them listens to or analyses the music.")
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
                Toggle("Living Cover", isOn: $appearance.livingCover)
                Toggle("Living Lyrics", isOn: $appearance.livingLyrics)
                Toggle("Layout colours", isOn: $appearance.layoutColors.animation(Motion.expand))
            }
            Section("Status") {
                LabeledContent("Reduce Motion", value: reduceMotion ? "On: motion held" : "Off")
                LabeledContent("Low Power Mode", value: PowerState.shared.lowPower ? "On: motion held" : "Off")
            }
        }
        .navigationTitle("Visual Studio")
        .themedCanvas()
        .accessibilityIdentifier("screen.visualStudio")
    }

    private var currentPack: String {
        ExperiencePack.allCases.first { $0.matches(appearance) }?.title ?? (appearance.experience.map { "\($0.title), customised" } ?? "None")
    }

    private var motionStatus: String {
        if !appearance.background.moves { return "Still" }
        if reduceMotion { return "Held still: Reduce Motion is on" }
        if PowerState.shared.lowPower { return "Held still: Low Power Mode is on" }
        if appearance.motionIntensity == .off { return "Held still: Motion is off" }
        return "Moving · generated motion"
    }

    private func link<Destination: View>(_ title: String, _ value: String, _ symbol: String, _ id: String,
                                         @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink(destination: destination) {
            LabeledContent { Text(value) } label: { Label(title, systemImage: symbol) }
        }
        .accessibilityIdentifier(id)
    }

    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, id: String,
                        format: @escaping (Double) -> String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent(title, value: format(value.wrappedValue))
            Slider(value: value, in: range)
                .accessibilityLabel(title)
                .accessibilityValue(format(value.wrappedValue))
                .accessibilityIdentifier(id)
        }
    }
}

// MARK: - Experience Packs

/// A pack as a small card: its theme's canvas and accent, its background moving behind its name.
struct ExperiencePackCard: View {
    let pack: ExperiencePack
    let selected: Bool
    let action: () -> Void

    var body: some View {
        let theme = AppearanceTheme.resolve(pack.theme, systemIsDark: true)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .bottomLeading) {
                    BackgroundCanvas(background: pack.background, accent: theme.accentColor, canvas: theme.canvasColor, dark: theme.isDark)
                    Image(systemName: pack.symbol)
                        .font(.title2)
                        .foregroundStyle(theme.accentColor)
                        .padding(12)
                }
                .frame(height: 110)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(selected ? theme.accentColor : Color.primary.opacity(0.1), lineWidth: selected ? 3 : 0.5)
                }
                .environment(\.colorScheme, theme.isDark ? .dark : .light)
                Text(pack.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("pack.\(pack.rawValue)")
    }
}

struct ExperiencePackGalleryScreen: View {
    @Bindable private var appearance = AppearanceStore.shared

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                ForEach(ExperiencePack.allCases) { pack in
                    let selected = pack.matches(appearance)
                    VStack(alignment: .leading, spacing: 10) {
                        ExperiencePackCard(pack: pack, selected: selected) {
                            withAnimation(Motion.palette) { pack.apply(to: appearance) }
                        }
                        Text(pack.concept).font(.callout)
                        Text("\(pack.theme.title) theme · \(pack.background.title) · Home \(pack.home.title) · Library \(pack.library.title) · Player \(pack.player.title) · \(pack.preset.title)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .themedCard()
                }
            }
            .padding(Space.inset)
        }
        .navigationTitle("Experience Packs")
        .themedCanvas()
        .accessibilityIdentifier("screen.packGallery")
    }
}

// MARK: - Backgrounds

struct BackgroundGalleryScreen: View {
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(PlayerController.self) private var player

    var body: some View {
        ScrollView {
            Text("The background behind every tab. Moving ones are generated motion: they never analyse the music, and they hold still with Reduce Motion, Motion off or Low Power Mode.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, Space.inset)
                .padding(.top, 8)
            LazyVGrid(columns: galleryColumns, spacing: 18) {
                ForEach(AppBackground.allCases) { background in
                    GalleryTile(title: background.title, summary: background.summary, selected: appearance.background == background,
                                badge: background.moves ? "Generated motion" : nil) {
                        withAnimation(Motion.expand) { appearance.background = background }
                    } preview: {
                        BackgroundCanvas(background: background, tuning: appearance.backgroundTuning, accent: theme.accentColor,
                                         canvas: theme.id == .system ? Color(uiColor: .systemBackground) : theme.canvasColor,
                                         dark: colorScheme == .dark || background.forcesDark, artwork: player.currentSong?.thumbnailUrl)
                    }
                    .accessibilityIdentifier("background.\(background.rawValue)")
                }
            }
            .padding(Space.inset)
        }
        .navigationTitle("Backgrounds")
        .themedCanvas()
        .accessibilityIdentifier("screen.backgroundGallery")
    }
}

// MARK: - Home gallery minis for the experience layouts

/// A miniature hero for each Phase 3 Home layout, in its own visual language.
struct ExperienceMiniHero: View {
    let style: HomeStyle
    let art: String?
    let palette: ArtworkPalette
    let w: CGFloat
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let accent = style.accent(in: theme)
        switch style {
        case .pureLiquid:
            GalleryArt(art: art, palette: palette).frame(width: w - 12, height: w * 0.7)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding(6)
                .glassSurface(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .liquidSheen(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        case .auroraFlow:
            GalleryArt(art: art, palette: palette).frame(width: w, height: w * 0.62)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .background {
                    LayoutClock { t in AuroraFrame(t: t * 0.25, colors: [accent, RGB(hex: 0x8B5CF6).color, RGB(hex: 0x38BDF8).color]) }
                        .clipShape(Capsule()).padding(-8).blur(radius: 12)
                }
        case .livingCinema:
            GalleryArt(art: art, palette: palette).frame(width: w + 20, height: w * 1.05).offset(x: -10)
                .overlay(alignment: .bottomLeading) {
                    Text("NOW SHOWING").font(.system(size: 7, weight: .bold)).tracking(1).foregroundStyle(accent).padding(6)
                }
        case .liquidChrome:
            GalleryArt(art: art, palette: palette).frame(width: w, height: w * 0.75)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .chromeRim(in: RoundedRectangle(cornerRadius: 10, style: .continuous), width: 2)
        case .nebulaGlass:
            GalleryArt(art: art, palette: palette).frame(width: w * 0.62, height: w * 0.62)
                .clipShape(Circle())
                .padding(5)
                .glassSurface(in: Circle())
                .shadow(color: accent.opacity(0.6), radius: 12)
                .frame(maxWidth: .infinity)
        case .liquidEmerald:
            LayoutClock { t in
                GalleryArt(art: art, palette: palette).frame(width: w, height: w * 0.8)
                    .clipShape(TideShape(phase: t * 0.9, amplitude: 5, depth: 0.85))
            }
            .frame(width: w, height: w * 0.8)
        case .spatialGlass:
            ZStack {
                ForEach([2, 1, 0], id: \.self) { i in
                    GalleryArt(art: art, palette: palette).frame(width: w * 0.5, height: w * 0.55)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .padding(3)
                        .glassSurface(in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .scaleEffect(1 - CGFloat(i) * 0.12)
                        .rotation3DEffect(.degrees(i == 0 ? 0 : (i == 1 ? -20 : 20)), axis: (x: 0, y: 1, z: 0))
                        .offset(x: i == 0 ? 0 : (i == 1 ? -w * 0.24 : w * 0.24))
                }
            }
            .frame(width: w, height: w * 0.62)
        case .crimsonEclipse:
            ZStack {
                LayoutClock { t in
                    Circle().stroke(AngularGradient(colors: [accent, .clear, RGB(hex: 0xFF8A3D).color, .clear, accent], center: .center, angle: .degrees(t * 14)),
                                    lineWidth: 8).blur(radius: 6)
                }
                .frame(width: w * 0.62, height: w * 0.62)
                GalleryArt(art: art, palette: palette).frame(width: w * 0.52, height: w * 0.52).clipShape(Circle())
            }
            .frame(maxWidth: .infinity)
        default:
            EmptyView()
        }
    }
}

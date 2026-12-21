import BitChordCore
import PhotosUI
import SwiftUI
import Theming

// Visual Studio: one place for the whole look. Experience Packs set everything at once; below them
// every part (theme, background, Home, Library and player layouts) is chosen independently, and the
// background's brightness and intensity are tuned live. Everything is saved in AppearanceStore as it
// changes. Every background is still (Phase 4).

struct VisualStudioScreen: View {
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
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
                            Text(appearance.background.title).font(.inter(17, .medium, relativeTo: .body))
                            Text(appearance.background.summary).font(.inter(12, .regular, relativeTo: .caption))
                        }
                        .padding(12)
                        .glassSurface(in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .padding(10)
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                    .listRowBackground(Color.clear)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("studio.preview")
            }
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        RandomPackCard().frame(width: 150)
                        ForEach(ExperiencePack.pickerOrder) { pack in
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
                Text("A pack sets the theme, background and layouts together. Change any part afterwards and the rest stays.")
            }
            Section("Independently") {
                link("Theme", appearance.theme.title, "paintpalette", "studio.theme") { ThemeGalleryScreen() }
                link("Background", appearance.background.title, appearance.background.symbol, "studio.background") { BackgroundGalleryScreen() }
                link("Home layout", appearance.homeStyle.title, appearance.homeStyle.symbol, "studio.home") { HomeLayoutGalleryScreen() }
                link("Library layout", appearance.libraryAppearance.title, appearance.libraryAppearance.symbol, "studio.library") { LibraryLayoutGalleryScreen() }
                link("Now Playing layout", appearance.playerStyle.title, appearance.playerStyle.symbol, "studio.player") { PlayerLayoutGalleryScreen() }
            }
            Section {
                slider("Brightness", value: $appearance.backgroundTuning.brightness, range: BackgroundTuning.brightnessRange, id: "studio.brightness") { "\(Int(($0 * 100).rounded()))%" }
                slider("Intensity", value: $appearance.backgroundTuning.intensity, range: BackgroundTuning.intensityRange, id: "studio.intensity") { "\(Int(($0 * 100).rounded()))%" }
                slider("Liquidity", value: $appearance.liquidity, range: AppearanceStore.liquidityRange, id: "studio.liquidity") { "\(Int(($0 * 100).rounded()))%" }
                Button("Reset background tuning") { withAnimation { appearance.backgroundTuning = BackgroundTuning() } }
                    .disabled(appearance.backgroundTuning == BackgroundTuning())
            } header: {
                Text("Background")
            } footer: {
                Text("Backgrounds are still: drawn once from your theme's colours (Artwork Adaptive: the playing cover's). None of them analyses the music.")
            }
            Section {
                NavigationLink { AppearanceHubScreen() } label: {
                    Label("Motion, glass and lyrics", systemImage: "slider.horizontal.3")
                }
                .accessibilityIdentifier("studio.more")
            }
        }
        .navigationTitle("Visual Studio")
        .themedCanvas()
        .accessibilityIdentifier("screen.visualStudio")
    }

    private var currentPack: String {
        ExperiencePack.allCases.first { $0.matches(appearance) }?.title ?? (appearance.experience.map { "\($0.title), customised" } ?? "None")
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

/// A pack as a small card: its theme's canvas and accent, its background behind its name.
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
                    // The Home's own light, for the packs that have one.
                    if ExperiencePack.homePacks.contains(pack) {
                        ConceptBackdrop(style: pack.home).environment(\.globalBackgroundActive, false)
                    }
                    Image(systemName: pack.symbol)
                        .font(.title2)
                        .foregroundStyle(theme.accentColor)
                        .padding(12)
                }
                .frame(height: 110)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    if pack == .recommended {
                        Text("Recommended")
                            .font(.inter(11, .medium, relativeTo: .caption2))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(theme.accentColor, in: Capsule())
                            .foregroundStyle(theme.isDark ? .black : .white)
                            .padding(8)
                    }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(selected ? theme.accentColor : Color.primary.opacity(0.1), lineWidth: selected ? 3 : 0.5)
                }
                .environment(\.colorScheme, theme.isDark ? .dark : .light)
                Text(pack.title).font(.inter(15, .medium, relativeTo: .subheadline)).foregroundStyle(.primary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("pack.\(pack.rawValue)")
    }
}

/// The Random card at the head of every pack list: a new mix on each press (``RandomLook``).
struct RandomPackCard: View {
    var body: some View {
        Button {
            Haptics.shared.play(.select)
            withAnimation(Motion.palette) { RandomLook.apply(to: AppearanceStore.shared) }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .bottomLeading) {
                    LinearGradient(colors: [RGB(hex: 0x7C5CFF).color, RGB(hex: 0xFF5C8A).color, RGB(hex: 0xFFB547).color],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "shuffle")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(12)
                }
                .frame(height: 110)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    Text("Surprise me")
                        .font(.inter(11, .medium, relativeTo: .caption2))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.black.opacity(0.35), in: Capsule())
                        .foregroundStyle(.white)
                        .padding(8)
                }
                Text("Random").font(.inter(15, .medium, relativeTo: .subheadline)).foregroundStyle(.primary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Random")
        .accessibilityHint("Applies a new random theme, background and layouts each time.")
        .accessibilityIdentifier("pack.random")
    }
}

struct ExperiencePackGalleryScreen: View {
    @Bindable private var appearance = AppearanceStore.shared

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    RandomPackCard()
                    Text("A new mix on every tap: a random theme, background, Home, player and Library. Keep tapping until one feels right.")
                        .font(.inter(16, .regular, relativeTo: .callout))
                }
                .padding(14)
                .themedCard()
                ForEach(ExperiencePack.pickerOrder) { pack in
                    let selected = pack.matches(appearance)
                    VStack(alignment: .leading, spacing: 10) {
                        ExperiencePackCard(pack: pack, selected: selected) {
                            withAnimation(Motion.palette) { pack.apply(to: appearance) }
                        }
                        Text(pack.concept).font(.inter(16, .regular, relativeTo: .callout))
                        Text("\(pack.theme.title) theme · \(pack.background.title) · Home \(pack.home.title) · Library \(pack.library.title) · Player \(pack.player.title)")
                            .font(.inter(12, .regular, relativeTo: .caption))
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .themedCard()
                }
                CustomPacksSection()
                    .padding(.top, 8)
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
    @Bindable private var photo = PhotoBackground.shared
    @State private var choosingPhoto = false
    @State private var picked: PhotosPickerItem?
    @State private var photoFailed = false
    @State private var customising = false

    var body: some View {
        ScrollView {
            Text("The background behind every tab. All are still, so they cost nothing while you read. Artwork Glow, Artwork Adaptive, Artwork Silk and Artwork Liquid change colour with the song. My Photo uses a picture of your own. Set the strength with Intensity below.")
                .font(.inter(13, .regular, relativeTo: .footnote))
                .foregroundStyle(.secondary)
                .padding(.horizontal, Space.inset)
                .padding(.top, 8)
            // Above the grid, for whichever background is chosen: its colours, to change on your own.
            if appearance.background.isCustomisable {
                Button { customising = true } label: {
                    Label("Customise \(appearance.background.title) on your own", systemImage: "paintpalette")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal, Space.inset)
                .padding(.top, 12)
                .accessibilityIdentifier("backgrounds.customise")
            }
            LazyVGrid(columns: galleryColumns, spacing: 18) {
                ForEach(AppBackground.allCases) { background in
                    GalleryTile(title: background.title, summary: background.summary, selected: appearance.background == background) {
                        if background == .myPhoto, photo.image == nil {
                            choosingPhoto = true
                        } else {
                            withAnimation(Motion.expand) { appearance.background = background }
                        }
                    } preview: {
                        BackgroundCanvas(background: background, tuning: appearance.backgroundTuning, accent: theme.accentColor,
                                         canvas: theme.id == .system ? Color(uiColor: .systemBackground) : theme.canvasColor,
                                         dark: colorScheme == .dark || background.forcesDark, artwork: player.currentSong?.thumbnailUrl)
                    }
                    .accessibilityIdentifier("background.\(background.rawValue)")
                }
            }
            .padding(Space.inset)
            // The strength of whichever background is chosen (the same tuning as Visual Studio's).
            VStack(alignment: .leading, spacing: 14) {
                if appearance.background == .myPhoto {
                    Button("Change Photo", systemImage: "photo.on.rectangle") { choosingPhoto = true }
                        .accessibilityIdentifier("backgrounds.changePhoto")
                    tuningSlider("Blur", value: $photo.blur, range: 0...1, id: "backgrounds.blur")
                }
                tuningSlider("Intensity", value: $appearance.backgroundTuning.intensity, range: BackgroundTuning.intensityRange, id: "backgrounds.intensity")
                tuningSlider("Brightness", value: $appearance.backgroundTuning.brightness, range: BackgroundTuning.brightnessRange, id: "backgrounds.brightness")
                tuningSlider("Liquidity", value: $appearance.liquidity, range: AppearanceStore.liquidityRange, id: "backgrounds.liquidity")
                Button("Reset") { withAnimation { appearance.backgroundTuning = BackgroundTuning() } }
                    .disabled(appearance.backgroundTuning == BackgroundTuning())
            }
            .padding(16)
            .themedCard()
            .padding(.horizontal, Space.inset)
            .padding(.bottom, 24)
            .disabled(!appearance.background.isGlobal || appearance.background == .pureBlack)
        }
        .photosPicker(isPresented: $choosingPhoto, selection: $picked, matching: .images)
        .sheet(isPresented: $customising) { BackgroundColorEditor(background: appearance.background) }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), photo.use(data) {
                    withAnimation(Motion.expand) { appearance.background = .myPhoto }
                } else {
                    photoFailed = true
                }
                picked = nil
            }
        }
        .alert("Couldn't use that photo", isPresented: $photoFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Try a different one.")
        }
        .navigationTitle("Backgrounds")
        .themedCanvas()
        .accessibilityIdentifier("screen.backgroundGallery")
    }

    private func tuningSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, id: String) -> some View {
        let percent = "\(Int((value.wrappedValue * 100).rounded()))%"
        return VStack(alignment: .leading, spacing: 4) {
            LabeledContent(title, value: percent)
            Slider(value: value, in: range)
                .tint(theme.accentColor)
                .accessibilityLabel(title)
                .accessibilityValue(percent)
                .accessibilityIdentifier(id)
        }
    }
}

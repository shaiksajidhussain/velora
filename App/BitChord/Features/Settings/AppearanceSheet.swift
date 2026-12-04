import BitChordCore
import SwiftUI
import Theming

/// The palette button's sheet (Home's header, as in the original VELORA Home): every appearance
/// gallery behind one live preview of what is chosen now — Experience Packs, theme, Home, player and
/// Library layouts, background — and Visual Studio. Each tile opens the full gallery. Drawn in the
/// app's theme like every other sheet.
struct AppearanceSheet: View {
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
                        packStrip
                        LazyVGrid(columns: columns, spacing: 14) {
                            tile("Theme", appearance.theme.title, id: "themes") {
                                ThemePreview(theme: appearance.resolvedTheme)
                            } destination: { ThemeGalleryScreen() }
                            tile("Background", appearance.background.title, id: "background") {
                                BackgroundCanvas(background: appearance.background, tuning: appearance.backgroundTuning, accent: theme.accentColor,
                                                 canvas: theme.id == .system ? Color(uiColor: .systemBackground) : theme.canvasColor,
                                                 dark: colorScheme == .dark, artwork: art)
                            } destination: { BackgroundGalleryScreen() }
                            tile("Home", appearance.homeStyle.title, id: "home") {
                                HomeLayoutPreview(style: appearance.homeStyle, palette: palette, art: art)
                            } destination: { HomeLayoutGalleryScreen() }
                            tile("Now Playing", appearance.playerStyle.title, id: "player") {
                                PlayerLayoutPreview(style: appearance.playerStyle, palette: palette, art: art)
                            } destination: { PlayerLayoutGalleryScreen() }
                            tile("Library", appearance.libraryAppearance.title, id: "library") {
                                LibraryLayoutPreview(layout: appearance.libraryAppearance, palette: palette, art: art)
                            } destination: { LibraryLayoutGalleryScreen() }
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

    private var packStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Experience Packs").font(.subheadline.weight(.semibold)).padding(.horizontal, Space.inset)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    RandomPackCard().frame(width: 132)
                    ForEach(ExperiencePack.allCases) { pack in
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
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                Text(value).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("appearanceSheet.\(id)")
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

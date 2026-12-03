import BitChordCore
import SwiftUI
import Theming

/// Player Appearance, opened from the song menu while the player is up: the layout, its visual
/// preset, Living Cover and the artwork backdrop's strength, with live previews. It replaces the
/// switcher and the motion badge that used to float over the cover. Whether a layout's motion is
/// generated is said here, in words, and never over the player itself.
struct PlayerAppearanceSheet: View {
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(PlayerController.self) private var player

    var body: some View {
        NavigationStack {
            NowPlayingPalette { palette, art in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        section("Layout") {
                            ScrollViewReader { reader in
                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(spacing: 12) {
                                        ForEach(PlayerStyle.allCases) { style in
                                            layoutTile(style, palette: palette, art: art).id(style)
                                        }
                                    }
                                    .padding(.horizontal, Space.inset)
                                }
                                .onAppear { reader.scrollTo(appearance.playerStyle, anchor: .center) }
                            }
                        }
                        if appearance.playerStyle.usesVisualEngine {
                            section("Visual preset") {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(spacing: 10) {
                                        ForEach(VisualPreset.allCases) { preset in
                                            presetTile(preset, palette: palette)
                                        }
                                    }
                                    .padding(.horizontal, Space.inset)
                                }
                            }
                        }
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Background intensity").font(.subheadline.weight(.semibold))
                                Slider(value: $appearance.playerBackdropIntensity, in: AppearanceStore.playerBackdropRange) {
                                    Text("Background intensity")
                                } minimumValueLabel: {
                                    Image(systemName: "circle.lefthalf.filled").font(.caption)
                                } maximumValueLabel: {
                                    Image(systemName: "circle.fill").font(.caption)
                                }
                                .accessibilityIdentifier("playerAppearance.intensity")
                            }
                            Toggle("Living Cover", isOn: $appearance.livingCover)
                        }
                        .padding(.horizontal, Space.inset)
                        motionNote
                            .padding(.horizontal, Space.inset)
                    }
                    .padding(.vertical, 12)
                }
            }
            .navigationTitle("Player Appearance")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(.ultraThinMaterial)
        .preferredColorScheme(.dark)
        .accessibilityIdentifier("sheet.playerAppearance")
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.subheadline.weight(.semibold)).padding(.horizontal, Space.inset)
            content()
        }
    }

    private func layoutTile(_ style: PlayerStyle, palette: ArtworkPalette, art: String?) -> some View {
        let selected = appearance.playerStyle == style
        return Button {
            withAnimation(Motion.expand) { appearance.playerStyle = style }
        } label: {
            VStack(spacing: 6) {
                PlayerLayoutPreview(style: style, preset: appearance.visualPreset, palette: palette, art: art)
                    .frame(width: 96, height: 156)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(selected ? Color.white : .white.opacity(0.12), lineWidth: selected ? 2.5 : 0.5)
                    }
                Text(style.title).font(.caption.weight(selected ? .semibold : .regular)).lineLimit(1)
                    .frame(width: 96)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("playerAppearance.\(style.rawValue)")
    }

    private func presetTile(_ preset: VisualPreset, palette: ArtworkPalette) -> some View {
        let selected = appearance.visualPreset == preset
        return Button {
            withAnimation(Motion.expand) { appearance.visualPreset = preset }
        } label: {
            VStack(spacing: 6) {
                VisualPresetView(preset: preset, palette: palette, isPlaying: player.isPlaying, position: { [player] in player.position })
                    .frame(width: 76, height: 76)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(selected ? Color.white : .white.opacity(0.12), lineWidth: selected ? 2.5 : 0.5)
                    }
                Text(preset.title).font(.caption2).lineLimit(1).frame(width: 76)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(preset.title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    /// The honest line about motion, for the layout chosen.
    private var motionNote: some View {
        let style = appearance.playerStyle
        let text = style.hasGeneratedMotion
            ? "\(style.title) uses generated motion: animation drawn from the artwork's colours and the playback clock. It does not listen to or analyse the audio."
            : "\(style.title) has no generated motion. Clips that play on the cover are the track's own canvas, when one exists."
        return Label {
            Text(text).font(.footnote).foregroundStyle(.secondary)
        } icon: {
            Image(systemName: style.hasGeneratedMotion ? "sparkles" : "info.circle").foregroundStyle(.secondary)
        }
        .accessibilityIdentifier("playerAppearance.motionNote")
    }
}

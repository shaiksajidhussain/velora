import VeloraCore
import SwiftUI
import Theming

/// Player Appearance, opened from the song menu (or the palette disc at the top of the player) while the player
/// is up: the layout, the progress bar, the buttons and the artwork backdrop's strength, with live
/// previews, so the player can be restyled without leaving it. Phase 4 removed the visual presets and Living Cover: the
/// player's backdrops are still, and only Vinyl's record turns while the song plays.
struct PlayerAppearanceSheet: View {
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var appSettings

    var body: some View {
        NavigationStack {
            NowPlayingPalette { palette, art in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        section("Layout") {
                            ScrollViewReader { reader in
                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(spacing: 12) {
                                        ForEach(PlayerStyle.pickerOrder) { style in
                                            layoutTile(style, palette: palette, art: art).id(style)
                                        }
                                    }
                                    .padding(.horizontal, Space.inset)
                                }
                                .onAppear { reader.scrollTo(appearance.playerStyle, anchor: .center) }
                            }
                        }
                        section("Progress bar") {
                            ScrollViewReader { reader in
                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(spacing: 10) {
                                        ForEach(ProgressStyle.allCases) { style in
                                            progressTile(style).id(style)
                                        }
                                    }
                                    .padding(.horizontal, Space.inset)
                                }
                                .onAppear { reader.scrollTo(appearance.progress.style, anchor: .center) }
                            }
                        }
                        section("Buttons") {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(ControlStyle.allCases) { style in
                                        chip(style.title, selected: appearance.controlStyle == style, id: "playerAppearance.controls.\(style.rawValue)") {
                                            appearance.controlStyle = style
                                        }
                                    }
                                }
                                .padding(.horizontal, Space.inset)
                            }
                        }
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Background intensity").font(.inter(15, .medium, relativeTo: .subheadline))
                                Slider(value: $appearance.playerBackdropIntensity, in: AppearanceStore.playerBackdropRange) {
                                    Text("Background intensity")
                                } minimumValueLabel: {
                                    Image(systemName: "circle.lefthalf.filled").font(.caption)
                                } maximumValueLabel: {
                                    Image(systemName: "circle.fill").font(.caption)
                                }
                                .accessibilityIdentifier("playerAppearance.intensity")
                            }
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Liquidity").font(.inter(15, .medium, relativeTo: .subheadline))
                                Slider(value: $appearance.liquidity, in: AppearanceStore.liquidityRange) {
                                    Text("Liquidity")
                                } minimumValueLabel: {
                                    Image(systemName: "drop").font(.caption)
                                } maximumValueLabel: {
                                    Image(systemName: "drop.fill").font(.caption)
                                }
                                .accessibilityIdentifier("playerAppearance.liquidity")
                            }
                        }
                        .padding(.horizontal, Space.inset)
                        // The same switch as Settings, so it can be flipped without leaving the player.
                        Toggle(L10n.hideVolumeBar, isOn: Bindable(appSettings).hideVolumeBar)
                            .padding(.horizontal, Space.inset)
                            .accessibilityIdentifier("playerAppearance.hideVolume")
                        if appearance.playerStyle == .vinyl {
                            Toggle("Turn the record while playing", isOn: $appearance.vinylTurns)
                                .padding(.horizontal, Space.inset)
                                .accessibilityIdentifier("playerAppearance.vinylTurns")
                        }
                        Button {
                            appearance.immersivePlayer = true
                            dismiss()
                        } label: {
                            Label("Hide controls", systemImage: "eye.slash")
                        }
                        .disabled(UIAccessibility.isVoiceOverRunning)
                        .padding(.horizontal, Space.inset)
                        .accessibilityHint("Shows only the artwork. Tap the screen to bring the controls back.")
                        .accessibilityIdentifier("playerAppearance.immersive")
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
            Text(title).font(.inter(15, .medium, relativeTo: .subheadline)).padding(.horizontal, Space.inset)
            content()
        }
    }

    private func layoutTile(_ style: PlayerStyle, palette: ArtworkPalette, art: String?) -> some View {
        let selected = appearance.playerStyle == style
        return Button {
            withAnimation(Motion.expand) { appearance.playerStyle = style }
        } label: {
            VStack(spacing: 6) {
                PlayerLayoutPreview(style: style, palette: palette, art: art)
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

    /// A still sample of one progress style, drawn by the player's own bar.
    private func progressTile(_ style: ProgressStyle) -> some View {
        let selected = appearance.progress.style == style
        var options = appearance.progress
        options.style = style
        return Button {
            withAnimation(Motion.expand) { appearance.progress.style = style }
        } label: {
            VStack(spacing: 6) {
                PlayerProgressBar(value: 0.42, onChange: { _ in })
                    .environment(\.progressOptions, options)
                    .allowsHitTesting(false)
                    .padding(.horizontal, 12)
                    .frame(width: 128, height: 52)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(selected ? Color.white : .white.opacity(0.12), lineWidth: selected ? 2.5 : 0.5)
                    }
                Text(style.title).font(.caption.weight(selected ? .semibold : .regular)).lineLimit(1)
                    .frame(width: 128)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("playerAppearance.progress.\(style.rawValue)")
    }

    private func chip(_ title: String, selected: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(selected ? .semibold : .regular))
                .padding(.horizontal, 14).padding(.vertical, 8)
                .foregroundStyle(selected ? Color.black : .white)
                .background(selected ? Color.white : .white.opacity(0.1), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(id)
    }

    /// The honest line about motion, for the layout chosen.
    private var motionNote: some View {
        let style = appearance.playerStyle
        let text = style.spinsSleeve && appearance.vinylTurns
            ? "The record turns while the song plays. Nothing else on the player moves by itself, and nothing analyses the audio."
            : "\(style.title) is still: its backdrop is drawn from the artwork's colours. Clips that play on the cover are the track's own canvas, when one exists."
        return Label {
            Text(text).font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary)
        } icon: {
            Image(systemName: "info.circle").foregroundStyle(.secondary)
        }
        .accessibilityIdentifier("playerAppearance.motionNote")
    }
}

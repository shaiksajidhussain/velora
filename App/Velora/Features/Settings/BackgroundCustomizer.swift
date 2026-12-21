import SwiftUI

/// "Customise on your own": the chosen background's own colours, which the person can change.
///
/// It starts from the colours the background already has, so opening it on Crimson Glow shows
/// Crimson Glow's red and changing it changes that. Each change is saved as it is made (and the
/// whole app's background follows), and Reset puts the original colours back.
struct BackgroundColorEditor: View {
    let background: AppBackground
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(PlayerController.self) private var player
    @Environment(\.dismiss) private var dismiss

    private var accentHex: UInt32 { UIColor(theme.accentColor).hexValue }
    private var defaults: [UInt32] { background.editableColors(accent: accentHex) }
    /// The colours in use: the person's, when they have set them.
    private var current: [UInt32] {
        let stored = appearance.customBackgroundColors[background.rawValue]
        return stored?.count == defaults.count ? stored ?? defaults : defaults
    }
    private var isChanged: Bool { appearance.customBackgroundColors[background.rawValue] != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    BackgroundCanvas(background: background, tuning: appearance.backgroundTuning, accent: theme.accentColor,
                                     canvas: theme.id == .system ? Color(uiColor: .systemBackground) : theme.canvasColor,
                                     dark: colorScheme == .dark || background.forcesDark, artwork: player.currentSong?.thumbnailUrl)
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.white.opacity(0.12)))
                        .accessibilityHidden(true)
                    Text("Change the colours of \(background.title). Everything behind your tabs follows as you pick.")
                        .font(.inter(13, .regular, relativeTo: .footnote))
                        .foregroundStyle(.secondary)
                    VStack(spacing: 0) {
                        ForEach(Array(current.enumerated()), id: \.offset) { index, hex in
                            ColorPicker(selection: binding(index, fallback: hex), supportsOpacity: false) {
                                Text(label(index))
                            }
                            .padding(.vertical, 10)
                            .accessibilityIdentifier("backgrounds.custom.color\(index)")
                            if index < current.count - 1 { Divider() }
                        }
                    }
                    .padding(.horizontal, 16)
                    .themedCard()
                    Button("Reset to original colours", role: .destructive) {
                        withAnimation { _ = appearance.customBackgroundColors.removeValue(forKey: background.rawValue) }
                    }
                    .disabled(!isChanged)
                    .accessibilityIdentifier("backgrounds.custom.reset")
                }
                .padding(Space.inset)
            }
            .navigationTitle("Customise \(background.title)")
            .navigationBarTitleDisplayMode(.inline)
            .themedCanvas()
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func label(_ index: Int) -> String {
        let labels = background.colorLabels
        return index < labels.count ? labels[index] : "Colour \(index + 1)"
    }

    private func binding(_ index: Int, fallback: UInt32) -> Binding<Color> {
        Binding(
            get: { RGB(hex: index < current.count ? current[index] : fallback).color },
            set: { newValue in
                var colours = current
                guard index < colours.count else { return }
                colours[index] = UIColor(newValue).hexValue
                appearance.customBackgroundColors[background.rawValue] = colours
            }
        )
    }
}

private extension UIColor {
    /// 0xRRGGBB in sRGB.
    var hexValue: UInt32 {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> UInt32 { UInt32((min(max(v, 0), 1) * 255).rounded()) }
        return (byte(r) << 16) | (byte(g) << 8) | byte(b)
    }
}

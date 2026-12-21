import SwiftUI

/// Settings → Appearance → Font Studio: the interface's face and size, the song titles' face,
/// size and weight, and a way to the lyrics' own. Every choice is seen at once in the preview,
/// drawn with the real environment the app uses.
struct FontStudioScreen: View {
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        List {
            Section {
                preview
                    .listRowInsets(EdgeInsets())
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("fontStudio.preview")
            } footer: {
                Text("The preview uses the same type as the rest of the app. Built-in iOS faces only: nothing is downloaded.")
            }
            Section("Interface") {
                familyGrid(selected: appearance.fonts.ui, id: "fontStudio.ui") { appearance.fonts.ui = $0 }
                Stepper(value: $appearance.fonts.uiSize, in: FontOptions.uiSizeRange) {
                    LabeledContent("Text size", value: sizeLabel)
                }
                .accessibilityIdentifier("fontStudio.uiSize")
            }
            Section {
                familyGrid(selected: appearance.fonts.titles, id: "fontStudio.titles") { appearance.fonts.titles = $0 }
                Picker("Weight", selection: $appearance.fonts.titleWeight) {
                    ForEach(FontWeightChoice.allCases) { Text($0.title).tag($0) }
                }
                .accessibilityIdentifier("fontStudio.titleWeight")
                LabeledSlider(title: "Size", value: $appearance.fonts.titleScale, range: FontOptions.titleScaleRange,
                              format: { "\(Int(($0 * 100).rounded())) %" })
                    .accessibilityIdentifier("fontStudio.titleScale")
            } header: {
                Text("Song titles")
            } footer: {
                Text("On the player, the mini player and track lists.")
            }
            Section {
                NavigationLink {
                    LyricsStudioScreen()
                } label: {
                    LabeledContent("Lyrics", value: "\(appearance.lyrics.font.title) · \(appearance.lyrics.layout.title)")
                }
                .accessibilityIdentifier("fontStudio.lyrics")
            } footer: {
                Text("Lyrics have their own face, size and weight in Lyrics Style Studio, with their layout.")
            }
            Section {
                Button("Reset fonts") { withAnimation(Motion.snappy) { appearance.resetFonts() } }
                    .accessibilityIdentifier("fontStudio.reset")
            }
        }
        .navigationTitle("Font Studio")
        .themedCanvas()
        .accessibilityIdentifier("screen.fontStudio")
    }

    private var sizeLabel: String {
        switch appearance.fonts.uiSize {
        case ..<(-1): "Smallest"
        case -1: "Smaller"
        case 0: "Default"
        case 1: "Larger"
        default: "Largest"
        }
    }

    /// A sample of the app: a heading, a song row and body text.
    private var preview: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow("Listen Now", color: theme.accentColor)
            Text("Made for you").font(.inter(22, .semibold, relativeTo: .title2))
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(LinearGradient(colors: [theme.accentColor, theme.accentColor.opacity(0.4)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Midnight Avenue").songTitleFont(17)
                    Text("Aurora Lane · 3:48").font(.inter(15, .regular, relativeTo: .subheadline)).foregroundStyle(.secondary)
                }
            }
            Text("Your daily mix is ready, with songs picked from what you played this week.")
                .font(.inter(17, .regular, relativeTo: .body)).foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func familyGrid(selected: FontFamily, id: String, set: @escaping (FontFamily) -> Void) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
            ForEach(FontFamily.allCases) { family in
                let on = family == selected
                Button {
                    withAnimation(Motion.snappy) { set(family) }
                } label: {
                    VStack(spacing: 2) {
                        Text("Aa").font(family.font(size: 26, weight: .semibold))
                        Text(family.title).font(.inter(12, .medium, relativeTo: .caption))
                        Text(family.faceName).font(.inter(11, .regular, relativeTo: .caption2)).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(on ? theme.accentColor.opacity(0.16) : Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(on ? theme.accentColor : .clear, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(family.title), \(family.faceName)")
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                .accessibilityIdentifier("\(id).\(family.rawValue)")
            }
        }
        .padding(.vertical, 4)
    }
}

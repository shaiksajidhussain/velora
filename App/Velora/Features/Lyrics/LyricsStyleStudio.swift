import SwiftUI

// Lyrics Style Studio: how the seven lyrics layouts change the panel, their backdrops, and the
// studio itself (a sheet from the lyrics, and a page in Settings → Appearance). The timing and the
// follow are the panel's own in every layout; nothing here runs a clock or an animation by itself.

extension LyricsTransition {
    /// Whether the rows behind the page fan out as it travels (Smooth and Zoom).
    var fans: Bool { self == .smooth || self == .scale }
    /// Whether the lines away from the singing blur (Smooth only).
    var blurs: Bool { self == .smooth }

    /// The row's scale for the transition, from the panel's own.
    func scale(_ standard: CGFloat, pressed: Bool, active: Bool) -> CGFloat {
        if pressed { return standard }
        switch self {
        case .smooth: return standard
        case .fade, .still: return 1
        case .scale: return active ? 1 : 0.86
        }
    }
}

extension LyricsOptions {
    /// A line's brightness, faded further away from the singing in the layouts that ask for it.
    func dimmed(_ alpha: Double, active: Bool) -> Double {
        active || dimFalloff >= 1 ? alpha : pow(alpha, 1 / dimFalloff)
    }
}

/// What the lyrics sit on. Still: drawn once, never animated.
struct LyricsBackdropLayer: View {
    let backdrop: LyricsBackdrop

    var body: some View {
        Group {
            switch backdrop {
            case .artwork:
                Color.clear
            case .dim:
                Color.black.opacity(0.34)
            case .solid:
                Color.black.opacity(0.9)
            case .glass:
                Color.clear
                    .glassSurface(in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
            case .letterbox:
                VStack(spacing: 0) {
                    LinearGradient(colors: [.black.opacity(0.85), .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 90)
                    Color.black.opacity(0.18)
                    LinearGradient(colors: [.black.opacity(0), .black.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 110)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Preview

/// Three lines of a song in the given options: the one being sung half lit. A still picture of the
/// panel's look, for the studio's tiles and its large preview.
struct LyricsStylePreview: View {
    let options: LyricsOptions
    var compact = false
    @Environment(\.appearanceTheme) private var theme

    private static let lines = ["Neon rivers in the rain", "we were singing out of key", "Hold the night a little longer"]

    var body: some View {
        let base: CGFloat = compact ? 15 : 27
        let size = base * CGFloat(options.scale)
        let alignment: HorizontalAlignment = options.align == .centre ? .center : (options.align == .trailing ? .trailing : .leading)
        let textAlign: TextAlignment = options.align == .centre ? .center : (options.align == .trailing ? .trailing : .leading)
        let gap = (compact ? 4 : 10) + options.spacing.gap * (compact ? 0.4 : 1)
        ZStack {
            LinearGradient(colors: [Color(red: 0.32, green: 0.16, blue: 0.42), Color(red: 0.07, green: 0.05, blue: 0.12)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            LyricsBackdropLayer(backdrop: options.backdrop).padding(compact ? -10 : 0)
            VStack(alignment: alignment, spacing: gap) {
                ForEach(Array(Self.lines.enumerated()), id: \.offset) { index, text in
                    line(text, active: index == 1, distance: abs(index - 1), size: size)
                        .multilineTextAlignment(textAlign)
                        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
                }
            }
            .padding(compact ? 10 : 22)
        }
        .clipped()
    }

    @ViewBuilder
    private func line(_ text: String, active: Bool, distance: Int, size: CGFloat) -> some View {
        let font = options.font.font(size: size, weight: active ? options.weight : options.weight)
        let alpha = options.dimmed(active ? 1 : LyricRowStyle.falloffAlpha[min(distance, 4)] * 0.55, active: active)
        let lit: Color = options.highlight == .accent ? theme.accentColor : .white
        let scale = options.transition.scale(1, pressed: false, active: active)
        Group {
            if active {
                // The first half sung, the rest waiting.
                let words = text.split(separator: " ")
                let half = words.count / 2 + 1
                (Text(words.prefix(half).joined(separator: " ") + " ").foregroundStyle(lit)
                    + Text(words.dropFirst(half).joined(separator: " ")).foregroundStyle(.white.opacity(0.45)))
                    .font(font)
                    .shadow(color: options.highlight == .glow ? theme.accentColor.opacity(0.8) : .clear, radius: compact ? 4 : 9)
                    .padding(.vertical, options.layout == .floatingGlass ? (compact ? 4 : 8) : 0)
                    .padding(.horizontal, options.layout == .floatingGlass ? (compact ? 6 : 12) : 0)
                    .background {
                        if options.layout == .floatingGlass {
                            RoundedRectangle(cornerRadius: compact ? 10 : 18, style: .continuous).fill(.white.opacity(0.16))
                                .overlay(RoundedRectangle(cornerRadius: compact ? 10 : 18, style: .continuous).strokeBorder(.white.opacity(0.3), lineWidth: 0.6))
                        }
                    }
            } else {
                Text(text).font(font).foregroundStyle(.white.opacity(alpha))
                    .blur(radius: options.transition.blurs ? (compact ? 0.6 : 1.4) : 0)
            }
        }
        .lineLimit(2)
        .minimumScaleFactor(0.6)
        .scaleEffect(scale, anchor: options.align == .centre ? .center : (options.align == .trailing ? .trailing : .leading))
    }
}

// MARK: - Controls

/// Every lyrics option, shared by the sheet on the player and the page in Settings.
struct LyricsStyleControls: View {
    @Bindable private var appearance = AppearanceStore.shared
    /// The sheet over the player is always dark; the Settings page follows the theme.
    var onDark = false

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            group("Layout") {
                ScrollViewReader { reader in
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 12) {
                            ForEach(LyricsLayout.allCases) { layout in layoutTile(layout).id(layout) }
                        }
                        .padding(.horizontal, Space.inset)
                    }
                    .onAppear { reader.scrollTo(appearance.lyrics.layout, anchor: .center) }
                }
            }
            group("Font") {
                chips(FontFamily.allCases, selected: appearance.lyrics.font, title: \.title, id: "lyricsStyle.font") { appearance.lyrics.font = $0 } label: { family in
                    Text(family.title).font(family.font(size: 15, weight: .semibold))
                }
                chips(FontWeightChoice.allCases, selected: appearance.lyrics.weight, title: \.title, id: "lyricsStyle.weight") { appearance.lyrics.weight = $0 } label: { w in
                    Text(w.title).font(appearance.lyrics.font.font(size: 14, weight: w))
                }
                HStack {
                    Image(systemName: "textformat.size.smaller").accessibilityHidden(true)
                    Slider(value: $appearance.lyrics.scale, in: LyricsOptions.scaleRange)
                        .accessibilityLabel("Lyrics size")
                        .accessibilityValue("\(Int(appearance.lyrics.scale * 100)) percent")
                        .accessibilityIdentifier("lyricsStyle.size")
                    Image(systemName: "textformat.size.larger").accessibilityHidden(true)
                }
                .padding(.horizontal, Space.inset)
            }
            group("Alignment") {
                Picker("Alignment", selection: $appearance.lyrics.align) {
                    ForEach(LyricsAlign.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Space.inset)
                .accessibilityIdentifier("lyricsStyle.align")
            }
            group("Highlight") {
                chips(LyricsHighlight.allCases, selected: appearance.lyrics.highlight, title: \.title, id: "lyricsStyle.highlight") { appearance.lyrics.highlight = $0 }
            }
            group("Spacing") {
                Picker("Spacing", selection: $appearance.lyrics.spacing) {
                    ForEach(LyricsSpacing.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Space.inset)
                .accessibilityIdentifier("lyricsStyle.spacing")
            }
            group("Background") {
                chips(LyricsBackdrop.allCases, selected: appearance.lyrics.backdrop, title: \.title, id: "lyricsStyle.backdrop") { appearance.lyrics.backdrop = $0 }
            }
            group("Transition") {
                chips(LyricsTransition.allCases, selected: appearance.lyrics.transition, title: \.title, id: "lyricsStyle.transition") { appearance.lyrics.transition = $0 }
            }
            HStack {
                Button("Back to \(appearance.lyrics.layout.title)") {
                    withAnimation(Motion.snappy) { appearance.lyrics = appearance.lyrics.layout.preset }
                }
                .disabled(appearance.lyrics.isPreset)
                .accessibilityIdentifier("lyricsStyle.resetLayout")
                Spacer()
                Button("Reset lyrics", role: .destructive) { withAnimation(Motion.snappy) { appearance.resetLyrics() } }
                    .accessibilityIdentifier("lyricsStyle.reset")
            }
            .font(.inter(15, .medium, relativeTo: .subheadline))
            .padding(.horizontal, Space.inset)
            Label("Every layout keeps the lyrics' own timings and follows the song the same way. The line being sung is the only thing that changes as it plays.", systemImage: "info.circle")
                .font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary)
                .padding(.horizontal, Space.inset)
        }
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.inter(15, .medium, relativeTo: .subheadline)).padding(.horizontal, Space.inset)
            content()
        }
    }

    private func layoutTile(_ layout: LyricsLayout) -> some View {
        let selected = appearance.lyrics.layout == layout
        return Button {
            Haptics.shared.play(.select)
            withAnimation(Motion.snappy) { appearance.lyrics = layout.preset }
        } label: {
            VStack(spacing: 6) {
                LyricsStylePreview(options: selected ? appearance.lyrics : layout.preset, compact: true)
                    .frame(width: 118, height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(selected ? Color.accentColor : .primary.opacity(0.12), lineWidth: selected ? 2.5 : 0.5)
                    }
                Text(layout.title).font(.caption.weight(selected ? .semibold : .regular)).lineLimit(1).frame(width: 118)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(layout.title)
        .accessibilityHint(layout.summary)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("lyricsStyle.layout.\(layout.rawValue)")
    }

    private func chips<T: Identifiable & Hashable & RawRepresentable, L: View>(
        _ all: [T], selected: T, title: KeyPath<T, String>, id: String, set: @escaping (T) -> Void,
        @ViewBuilder label: @escaping (T) -> L
    ) -> some View where T.RawValue == String {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(all) { value in
                    let on = value == selected
                    Button {
                        withAnimation(Motion.snappy) { set(value) }
                    } label: {
                        label(value)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .foregroundStyle(on ? (onDark ? Color.black : Color.white) : Color.primary)
                            .background(on ? (onDark ? Color.white : Color.accentColor) : Color.primary.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(value[keyPath: title])
                    .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                    .accessibilityIdentifier("\(id).\(value.rawValue)")
                }
            }
            .padding(.horizontal, Space.inset)
        }
    }

    private func chips<T: Identifiable & Hashable & RawRepresentable>(
        _ all: [T], selected: T, title: KeyPath<T, String>, id: String, set: @escaping (T) -> Void
    ) -> some View where T.RawValue == String {
        chips(all, selected: selected, title: title, id: id, set: set) { Text($0[keyPath: title]).font(.inter(15, .regular, relativeTo: .subheadline)) }
    }
}

/// From the lyrics on the player: the studio over the song, so the change is seen on the real lines.
struct LyricsAppearanceSheet: View {
    @Environment(\.dismiss) private var dismiss
    private var appearance: AppearanceStore { .shared }

    var body: some View {
        NavigationStack {
            ScrollView {
                LyricsStyleControls(onDark: true).padding(.vertical, 12)
            }
            .navigationTitle("Lyrics Style")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("lyricsStyle.done")
                }
            }
        }
        // Half height first, so the lines being restyled stay in view above it.
        .presentationDetents([.medium, .large])
        .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        .presentationBackground(.ultraThinMaterial)
        .preferredColorScheme(.dark)
        .accessibilityIdentifier("sheet.lyricsStyle")
    }
}

/// Settings → Appearance → Lyrics Style Studio.
struct LyricsStudioScreen: View {
    private var appearance: AppearanceStore { .shared }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                LyricsStylePreview(options: appearance.lyrics)
                    .frame(height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .padding(.horizontal, Space.inset)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Preview of \(appearance.lyrics.layout.title)")
                    .accessibilityIdentifier("lyricsStyle.preview")
                Text(appearance.lyrics.layout.summary).font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary)
                    .padding(.horizontal, Space.inset)
                LyricsStyleControls()
            }
            .padding(.vertical, 12)
        }
        .navigationTitle("Lyrics Style Studio")
        .themedCanvas()
        .accessibilityIdentifier("screen.lyricsStudio")
    }
}

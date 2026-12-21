import BitChordCore
import SwiftUI
import Theming
import UniformTypeIdentifiers

// Phase 5's studios: Custom Theme Studio (and its editor), Progress Bar Studio, Player Controls,
// the mini player, saved Experience Packs and day/night themes. Each choice is applied at once and
// saved on its own by AppearanceStore; none of them touches playback, accounts or the network.

// MARK: - Shared pieces

/// A colour well with a HEX field beside it, both editing the same HEX string.
struct HexColorField: View {
    let title: String
    @Binding var hex: String
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 12) {
            ColorPicker(title, selection: Binding(
                get: { (RGB(hexString: hex) ?? RGB(hex: 0x888888)).color },
                set: { hex = RGB(color: $0).hexString }
            ), supportsOpacity: false)
            TextField("#RRGGBB", text: $draft)
                .font(.body.monospaced())
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .multilineTextAlignment(.trailing)
                .frame(width: 96)
                .focused($focused)
                .onSubmit(commit)
                .onChange(of: focused) { _, now in if !now { commit() } }
                .accessibilityLabel("\(title) HEX")
        }
        .onAppear { draft = hex }
        .onChange(of: hex) { _, now in if !focused { draft = now } }
    }

    /// Takes the typed value when it reads as a colour; otherwise puts the last good one back.
    private func commit() {
        let typed = draft.trimmingCharacters(in: .whitespaces)
        if let rgb = RGB(hexString: typed.hasPrefix("#") ? typed : "#" + typed) {
            hex = rgb.hexString
        }
        draft = hex
    }
}

extension RGB {
    /// A SwiftUI colour's sRGB components.
    init(color: Color) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        self.init(r: min(max(Double(r), 0), 1), g: min(max(Double(g), 0), 1), b: min(max(Double(b), 0), 1))
    }
}

/// A file for sharing: the appearance JSON, written where ShareLink can hand it on.
enum AppearanceFile {
    static func write(_ data: Data, name: String) -> URL? {
        let safe = name.replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safe).velora.json")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// Reads a file the person picked (its security scope opened for the read only).
    static func read(_ url: URL) throws -> AppearanceArchive {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        return try AppearanceArchive.decode(Data(contentsOf: url))
    }
}

// MARK: - Custom Theme Studio

struct ThemeStudioScreen: View {
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(PlayerController.self) private var player
    @State private var coverPalette: ArtworkPalette?
    @State private var editing: CustomTheme?
    @State private var renaming: CustomTheme?
    @State private var newName = ""
    @State private var importing = false
    @State private var message: String?

    var body: some View {
        List {
            Section {
                if appearance.customThemes.isEmpty {
                    Text("No themes yet. Start from a template below, or from the playing cover.")
                        .foregroundStyle(.secondary)
                }
                ForEach(appearance.customThemes) { theme in
                    row(theme)
                }
            } header: {
                Text("My themes")
            } footer: {
                Text("A theme you make here colours every screen: Home, Explore, Search, Library, Profile, Settings, the menus and sheets. Now Playing keeps drawing over its artwork.")
            }
            Section("Start from a template") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(CustomTheme.templates) { template in
                            Button { create(from: template, name: template.name) } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    CustomThemeSwatch(theme: template).frame(width: 96, height: 120)
                                    Text(template.name).font(.inter(12, .medium, relativeTo: .caption)).lineLimit(1)
                                }
                                .frame(width: 96)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("New theme from \(template.name)")
                            .accessibilityIdentifier("themeStudio.template.\(template.name)")
                        }
                    }
                    .padding(.vertical, 6)
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                Button {
                    fromArtwork()
                } label: {
                    Label("From the playing cover", systemImage: "eyedropper")
                }
                .disabled(player.currentSong == nil)
                .accessibilityIdentifier("themeStudio.fromArtwork")
            }
            Section {
                Button { importing = true } label: { Label("Import from Files", systemImage: "square.and.arrow.down") }
                Button { paste() } label: { Label("Paste theme", systemImage: "doc.on.clipboard") }
                if !appearance.customThemes.isEmpty,
                   let url = AppearanceFile.write(AppearanceArchive.encode(themes: appearance.customThemes), name: "VELORA Themes") {
                    ShareLink(item: url) { Label("Export all themes", systemImage: "square.and.arrow.up") }
                }
            } header: {
                Text("Import and export")
            } footer: {
                if let message { Text(message) } else { Text("Themes travel as a small JSON file.") }
            }
        }
        .navigationTitle("Custom Theme Studio")
        // The playing cover's palette, from the shared cache, for "From the playing cover".
        .background {
            ArtworkPaletteReader(artwork: player.currentSong?.thumbnailUrl, artPixels: ArtworkSize.row) { palette in
                Color.clear.onChange(of: palette, initial: true) { _, now in coverPalette = now }
            }
            .accessibilityHidden(true)
        }
        .themedCanvas()
        .accessibilityIdentifier("screen.themeStudio")
        .sheet(item: $editing) { theme in
            NavigationStack {
                ThemeEditorScreen(original: theme) { saved in save(saved) }
            }
            .appearanceRoot(AppearanceStore.shared, fallback: nil, pinned: false)
        }
        .alert("Rename theme", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) { renaming = nil }
            Button("Rename") {
                if var theme = renaming {
                    theme.name = newName
                    save(theme.sanitised())
                }
                renaming = nil
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): take { try AppearanceFile.read(url) }
            case .failure: message = "That file couldn't be opened."
            }
        }
    }

    private func row(_ theme: CustomTheme) -> some View {
        let inUse = appearance.theme == .studio && appearance.customTheme?.id == theme.id
        return HStack(spacing: 12) {
            CustomThemeSwatch(theme: theme).frame(width: 44, height: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(theme.name).font(.inter(17, .medium, relativeTo: .body))
                Text("\(theme.fill.title) · \(theme.isDark ? "Dark" : "Light")").font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary)
            }
            Spacer()
            if inUse {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint).accessibilityLabel("In use")
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { use(theme) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Uses this theme")
        .accessibilityIdentifier("themeStudio.theme.\(theme.name)")
        .contextMenu { actions(theme) }
        .swipeActions {
            Button(role: .destructive) { delete(theme) } label: { Label("Delete", systemImage: "trash") }
            Button { editing = theme } label: { Label("Edit", systemImage: "slider.horizontal.3") }.tint(.accentColor)
        }
    }

    @ViewBuilder
    private func actions(_ theme: CustomTheme) -> some View {
        Button { use(theme) } label: { Label("Use", systemImage: "checkmark") }
        Button { editing = theme } label: { Label("Edit", systemImage: "slider.horizontal.3") }
        Button { newName = theme.name; renaming = theme } label: { Label("Rename", systemImage: "pencil") }
        Button { save(theme.duplicated()) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
        if let url = AppearanceFile.write(AppearanceArchive.encode(themes: [theme]), name: theme.name) {
            ShareLink(item: url) { Label("Export", systemImage: "square.and.arrow.up") }
        }
        Button(role: .destructive) { delete(theme) } label: { Label("Delete", systemImage: "trash") }
    }

    private func use(_ theme: CustomTheme) {
        withAnimation(Motion.palette) {
            appearance.customThemeID = theme.id
            appearance.theme = .studio
        }
    }

    private func create(from template: CustomTheme, name: String) {
        editing = template.duplicated(named: name)
    }

    private func fromArtwork() {
        guard let song = player.currentSong, let palette = coverPalette else {
            message = "The playing cover's colours aren't ready yet. Open Now Playing, then try again."
            return
        }
        editing = CustomTheme.fromArtwork(palette, name: song.title.isEmpty ? "From Artwork" : String(song.title.prefix(30)))
    }

    /// Adds a new theme or replaces one with the same identity.
    private func save(_ theme: CustomTheme) {
        if let i = appearance.customThemes.firstIndex(where: { $0.id == theme.id }) {
            appearance.customThemes[i] = theme
        } else {
            appearance.customThemes.append(theme)
        }
    }

    private func delete(_ theme: CustomTheme) {
        appearance.customThemes.removeAll { $0.id == theme.id }
        if appearance.customThemeID == theme.id {
            appearance.customThemeID = appearance.customThemes.first?.id
            if appearance.customThemes.isEmpty, appearance.theme == .studio { appearance.theme = .system }
        }
    }

    private func paste() {
        guard let text = UIPasteboard.general.string, let data = text.data(using: .utf8) else {
            message = "There's no theme on the clipboard."
            return
        }
        take { try AppearanceArchive.decode(data) }
    }

    private func take(_ read: () throws -> AppearanceArchive) {
        do {
            let archive = try read()
            appearance.customThemes += archive.themes
            appearance.customPacks += archive.packs
            let parts = [archive.themes.isEmpty ? nil : "\(archive.themes.count) theme\(archive.themes.count == 1 ? "" : "s")",
                         archive.packs.isEmpty ? nil : "\(archive.packs.count) pack\(archive.packs.count == 1 ? "" : "s")"].compactMap { $0 }
            message = parts.isEmpty ? "That file had nothing to import." : "Imported \(parts.joined(separator: " and "))."
        } catch {
            message = (error as? LocalizedError)?.errorDescription ?? "That file couldn't be read."
        }
    }
}

/// A theme in miniature: its fill, a card and a line of text in its colours.
struct CustomThemeSwatch: View {
    let theme: CustomTheme
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            theme.fillView
            VStack(alignment: .leading, spacing: 4) {
                Capsule().fill((RGB(hexString: theme.primaryText) ?? RGB(hex: 0xFFFFFF)).color).frame(width: 30, height: 5)
                Capsule().fill((RGB(hexString: theme.secondaryText) ?? RGB(hex: 0xAAAAAA)).color).frame(width: 20, height: 4)
                RoundedRectangle(cornerRadius: min(theme.cornerRadius / 3, 8))
                    .fill((RGB(hexString: theme.card) ?? RGB(hex: 0x222222)).color.opacity(theme.glassOpacity))
                    .frame(height: 16)
                    .overlay(alignment: .leading) {
                        Circle().fill((RGB(hexString: theme.accent) ?? RGB(hex: 0xFFB547)).color).frame(width: 8, height: 8).padding(.leading, 5)
                    }
            }
            .padding(7)
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.secondary.opacity(0.3), lineWidth: 0.5))
        .accessibilityHidden(true)
    }
}

// MARK: - Theme editor

struct ThemeEditorScreen: View {
    let original: CustomTheme
    let onSave: (CustomTheme) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var theme: CustomTheme

    init(original: CustomTheme, onSave: @escaping (CustomTheme) -> Void) {
        self.original = original
        self.onSave = onSave
        _theme = State(initialValue: original)
    }

    var body: some View {
        let resolved = AppearanceTheme.resolve(.studio, systemIsDark: true, studio: theme)
        List {
            Section {
                ThemeLivePreview(theme: resolved)
                    .frame(height: 220)
                    .listRowInsets(EdgeInsets())
            }
            Section("Name") {
                TextField("Name", text: $theme.name).accessibilityIdentifier("themeEditor.name")
            }
            Section {
                Picker("Fill", selection: $theme.fill) {
                    ForEach(ThemeFillKind.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                ForEach($theme.stops) { $stop in
                    VStack(alignment: .leading, spacing: 6) {
                        HexColorField(title: "Colour \((theme.stops.firstIndex { $0.id == stop.id } ?? 0) + 1)", hex: $stop.hex)
                        if theme.fill != .solid {
                            Slider(value: $stop.location, in: 0...1) { Text("Position") }
                                .accessibilityLabel("Position of this colour")
                                .accessibilityValue("\(Int(stop.location * 100)) percent")
                        }
                    }
                }
                .onDelete { offsets in
                    guard theme.stops.count - offsets.count >= CustomTheme.stopRange.lowerBound else { return }
                    theme.stops.remove(atOffsets: offsets)
                }
                if theme.stops.count < CustomTheme.stopRange.upperBound {
                    Button { addStop() } label: { Label("Add a colour", systemImage: "plus") }
                }
                if theme.fill == .linear {
                    LabeledSlider(title: "Direction", value: $theme.angle, range: 0...359, format: { "\(Int($0))°" })
                }
                if theme.fill == .radial || theme.fill == .mesh {
                    LabeledSlider(title: "Centre across", value: $theme.centerX, range: 0...1, format: { "\(Int($0 * 100))%" })
                    LabeledSlider(title: "Centre down", value: $theme.centerY, range: 0...1, format: { "\(Int($0 * 100))%" })
                }
            } header: {
                Text("Background")
            } footer: {
                Text("2 to 5 colours. Every fill is still: it is drawn once and never moves.")
            }
            Section("Colours") {
                HexColorField(title: "Accent", hex: $theme.accent)
                HexColorField(title: "Primary text", hex: $theme.primaryText)
                HexColorField(title: "Secondary text", hex: $theme.secondaryText)
                HexColorField(title: "Cards", hex: $theme.card)
                HexColorField(title: "Surfaces", hex: $theme.surface)
                Picker("Text contrast", selection: $theme.contrast) {
                    ForEach(ThemeTextContrast.allCases) { Text($0.title).tag($0) }
                }
                ContrastNote(theme: theme)
            }
            Section("Surfaces") {
                LabeledSlider(title: "Glass opacity", value: $theme.glassOpacity, range: 0.2...1, format: { "\(Int($0 * 100))%" })
                LabeledSlider(title: "Border intensity", value: $theme.borderIntensity, range: 0...1, format: { "\(Int($0 * 100))%" })
                LabeledSlider(title: "Corner radius", value: $theme.cornerRadius, range: CustomTheme.cornerRange, format: { "\(Int($0)) pt" })
            }
        }
        .navigationTitle(original.name.isEmpty ? "New theme" : original.name)
        .navigationBarTitleDisplayMode(.inline)
        .themedCanvas()
        .accessibilityIdentifier("screen.themeEditor")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    onSave(theme.sanitised())
                    dismiss()
                }
                .accessibilityIdentifier("themeEditor.save")
            }
        }
    }

    private func addStop() {
        let last = theme.stops.last?.hex ?? "#303040"
        theme.stops.append(ThemeStop(hex: last, location: 1))
        let n = Double(theme.stops.count - 1)
        for i in theme.stops.indices { theme.stops[i].location = Double(i) / max(n, 1) }
    }
}

/// A slider with its value written beside the title.
struct LabeledSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let format: (Double) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent(title, value: format(value))
            Slider(value: $value, in: range) { Text(title) }
                .accessibilityValue(format(value))
        }
    }
}

/// The text's contrast on the theme's canvas, as WCAG measures it.
private struct ContrastNote: View {
    let theme: CustomTheme
    var body: some View {
        let text = RGB(hexString: theme.primaryText) ?? RGB(hex: 0xFFFFFF)
        let ratio = Contrast.ratio(text, theme.canvas)
        Label(ratio >= 4.5 ? String(format: "Text contrast %.1f:1. Readable.", ratio)
                           : String(format: "Text contrast %.1f:1. Below 4.5:1, so hard to read.", ratio),
              systemImage: ratio >= 4.5 ? "checkmark.circle" : "exclamationmark.triangle")
            .font(.inter(13, .regular, relativeTo: .footnote))
            .foregroundStyle(ratio >= 4.5 ? Color.secondary : Color.orange)
    }
}

/// WCAG 2 contrast between two sRGB colours.
enum Contrast {
    static func relativeLuminance(_ c: RGB) -> Double {
        func channel(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b)
    }

    static func ratio(_ a: RGB, _ b: RGB) -> Double {
        let la = relativeLuminance(a), lb = relativeLuminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }
}

/// A screen in the theme being edited: its own canvas, cards and text, through the real tokens.
struct ThemeLivePreview: View {
    let theme: AppearanceTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Good evening").font(.inter(22, .semibold, relativeTo: .title2))
            HStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 6) {
                        RoundedRectangle(cornerRadius: 8).fill(theme.accentColor.opacity(0.3 + Double(i) * 0.2)).frame(height: 54)
                        Text(["Mix", "Albums", "Radio"][i]).font(.inter(12, .medium, relativeTo: .caption))
                        Text("Updated").font(.inter(11, .regular, relativeTo: .caption2)).foregroundStyle(.secondary)
                    }
                    .padding(8)
                    .themedCard()
                }
            }
            HStack {
                Text("Now playing").font(.inter(15, .medium, relativeTo: .subheadline))
                Spacer()
                Image(systemName: "play.fill").foregroundStyle(theme.accentColor)
            }
            .padding(12)
            .themedCard()
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .themedCanvas()
        .environment(\.appearanceTheme, theme)
        .modifier(PreviewText(studio: theme.studio))
        .environment(\.colorScheme, theme.isDark ? .dark : .light)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of the theme")
    }
}

private struct PreviewText: ViewModifier {
    let studio: CustomTheme?
    func body(content: Content) -> some View {
        if let studio, let p = RGB(hexString: studio.primaryText), let s = RGB(hexString: studio.secondaryText) {
            content.foregroundStyle(p.color, s.color)
        } else {
            content
        }
    }
}

// MARK: - Progress Bar Studio

struct ProgressStudioScreen: View {
    @Bindable private var appearance = AppearanceStore.shared
    @State private var sample = 0.38

    var body: some View {
        List {
            Section {
                VStack(spacing: 4) {
                    PlayerProgressBar(value: sample, onChange: { sample = $0 })
                    if appearance.progress.timeLabels != .hidden {
                        HStack {
                            Text("1:31")
                            Spacer()
                            Text(appearance.progress.timeLabels == .elapsedAndTotal ? "4:00" : "-2:29")
                        }
                        .font(.inter(12, .medium, relativeTo: .caption).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.55))
                    }
                }
                .padding(16)
                .background(LinearGradient(colors: [Color(white: 0.16), Color(white: 0.05)], startPoint: .top, endPoint: .bottom))
                .environment(\.progressOptions, appearance.progress)
                .listRowInsets(EdgeInsets())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Preview of \(appearance.progress.style.title)")
            } footer: {
                Text("Drag the preview to try it. On the player every style seeks the same way, and VoiceOver moves it 10 seconds at a time.")
            }
            Section("Style") {
                ForEach(ProgressStyle.allCases) { style in
                    Button {
                        appearance.progress.style = style
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(style.title).foregroundStyle(.primary)
                                Text(style.summary).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if appearance.progress.style == style { Image(systemName: "checkmark").foregroundStyle(.tint) }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(appearance.progress.style == style ? .isSelected : [])
                    .accessibilityIdentifier("progress.\(style.rawValue)")
                }
            }
            Section("Options") {
                if appearance.progress.style.takesThickness {
                    LabeledSlider(title: "Thickness", value: $appearance.progress.thickness, range: ProgressOptions.thicknessRange,
                                  format: { "\(Int($0)) pt" })
                }
                if appearance.progress.style != .thinLine {
                    Toggle("Show the handle", isOn: $appearance.progress.showsThumb)
                }
                Picker("Times", selection: $appearance.progress.timeLabels) {
                    ForEach(ProgressTimeLabels.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Own accent", isOn: Binding(
                    get: { appearance.progress.accentHex != nil },
                    set: { appearance.progress.accentHex = $0 ? AppearanceStore.shared.resolvedTheme.accent.hexString : nil }
                ))
                if appearance.progress.accentHex != nil {
                    HexColorField(title: "Accent", hex: Binding(
                        get: { appearance.progress.accentHex ?? "#FFFFFF" },
                        set: { appearance.progress.accentHex = $0 }
                    ))
                }
            }
            Section {
                Button("Reset progress bar") { appearance.resetProgress() }
            }
        }
        .navigationTitle("Progress Bar Studio")
        .themedCanvas()
        .accessibilityIdentifier("screen.progressStudio")
    }
}

// MARK: - Player Controls

struct PlayerControlsScreen: View {
    @Bindable private var appearance = AppearanceStore.shared

    var body: some View {
        List {
            Section {
                PlayerTransportRow(isPlaying: false, isLoading: false, previousEnabled: true, nextEnabled: true,
                                   compact: appearance.controlDensity == .compact,
                                   onPrevious: {}, onPlayPause: {}, onNext: {})
                    .environment(\.playerControlStyle, appearance.controlStyle)
                    .padding(.vertical, 8)
                    .background(LinearGradient(colors: [Color(white: 0.18), Color(white: 0.06)], startPoint: .top, endPoint: .bottom))
                    .listRowInsets(EdgeInsets())
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            Section("Buttons") {
                ForEach(ControlStyle.allCases) { style in
                    choice(style.title, style.summary, selected: appearance.controlStyle == style, id: "controls.\(style.rawValue)") {
                        appearance.controlStyle = style
                    }
                }
            }
            Section {
                Picker("Arrangement", selection: $appearance.controlDensity) {
                    ForEach(ControlDensity.allCases) { Text($0.title).tag($0) }
                }
            } footer: {
                Text("Compact gives the room to the artwork; spacious gives it to the controls.")
            }
            Section {
                ForEach(ArtworkPresentation.allCases) { presentation in
                    let reason = presentation.incompatibility(with: appearance.playerStyle)
                    choice(presentation.title, reason, selected: appearance.artworkPresentation == presentation,
                           id: "artwork.\(presentation.rawValue)") {
                        appearance.artworkPresentation = presentation
                    }
                    .disabled(reason != nil)
                }
            } header: {
                Text("Artwork")
            } footer: {
                Text("For the \(appearance.playerStyle.title) layout. Layouts built around one shape keep it.")
            }
            Section {
                Button("Reset controls and artwork") { appearance.resetControls() }
            }
        }
        .navigationTitle("Player Controls")
        .themedCanvas()
        .accessibilityIdentifier("screen.playerControls")
    }

    private func choice(_ title: String, _ detail: String?, selected: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(.primary)
                    if let detail { Text(detail).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary) }
                }
                Spacer()
                if selected { Image(systemName: "checkmark").foregroundStyle(.tint) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }
}

// MARK: - Mini player

struct MiniPlayerStyleScreen: View {
    @Bindable private var appearance = AppearanceStore.shared

    var body: some View {
        List {
            Section {
                ForEach(MiniPlayerStyle.allCases) { style in
                    Button {
                        appearance.miniPlayerStyle = style
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(style.title).foregroundStyle(.primary)
                                Text(style.summary).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if appearance.miniPlayerStyle == style { Image(systemName: "checkmark").foregroundStyle(.tint) }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(appearance.miniPlayerStyle == style ? .isSelected : [])
                    .accessibilityIdentifier("mini.\(style.rawValue)")
                }
            } footer: {
                Text("Every style keeps the same taps and swipes: tap to open, pull up, swipe for the next song.")
            }
        }
        .navigationTitle("Mini Player")
        .themedCanvas()
        .accessibilityIdentifier("screen.miniPlayerStyle")
    }
}

// MARK: - Day and night

struct ThemeScheduleScreen: View {
    @Bindable private var appearance = AppearanceStore.shared

    var body: some View {
        List {
            Section {
                Toggle("Day and night themes", isOn: $appearance.schedule.enabled)
                    .accessibilityIdentifier("schedule.enabled")
            } footer: {
                Text("Switches between two themes at the times you set, while the app is open. It doesn't change your chosen theme.")
            }
            if appearance.schedule.enabled {
                Section("Day") {
                    themePicker("Theme", $appearance.schedule.dayTheme)
                    DatePicker("Starts", selection: time($appearance.schedule.dayStarts), displayedComponents: .hourAndMinute)
                }
                Section("Night") {
                    themePicker("Theme", $appearance.schedule.nightTheme)
                    DatePicker("Starts", selection: time($appearance.schedule.nightStarts), displayedComponents: .hourAndMinute)
                }
            }
            Section {
                Toggle("Pure black in Low Power Mode", isOn: $appearance.lowPowerOLED)
                    .accessibilityIdentifier("schedule.lowPowerOLED")
            } footer: {
                Text("While Low Power Mode is on, the app uses Pure OLED Black, then goes back to your theme.")
            }
            Section {
                Toggle("Smooth 60 fps", isOn: Bindable(PowerState.shared).limitTo60)
                    .accessibilityIdentifier("schedule.limitTo60")
            } footer: {
                Text("On a 120 Hz iPhone, the player and lyrics animations hold to 60 fps. Turn it on if scrolling, lyrics or covers stutter at 120 Hz. It applies to the next song or screen you open.")
            }
        }
        .navigationTitle("Day, Night and Power")
        .themedCanvas()
        .accessibilityIdentifier("screen.themeSchedule")
    }

    private func themePicker(_ title: String, _ value: Binding<String>) -> some View {
        Picker(title, selection: value) {
            ForEach(ThemeID.builtIn) { Text($0.title).tag($0.rawValue) }
            if !appearance.customThemes.isEmpty { Text("My Theme").tag(ThemeID.studio.rawValue) }
        }
    }

    /// Minutes after midnight as a time of day.
    private func time(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0, of: Date()) ?? Date() },
            set: {
                let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
                minutes.wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            }
        )
    }
}

// MARK: - Custom Experience Packs

extension CustomPack {
    /// Everything the store has set now.
    @MainActor static func capture(_ store: AppearanceStore, name: String) -> CustomPack {
        CustomPack(name: name, theme: store.theme.rawValue, customTheme: store.theme == .studio ? store.customTheme?.id : nil,
                   background: store.background.rawValue, home: store.homeStyle.rawValue, library: store.libraryAppearance.rawValue,
                   player: store.playerStyle.rawValue, progress: store.progress, controls: store.controlStyle.rawValue,
                   density: store.controlDensity.rawValue, miniPlayer: store.miniPlayerStyle.rawValue,
                   artwork: store.artworkPresentation.rawValue, glass: store.glassIntensity.rawValue,
                   fonts: store.fonts, lyrics: store.lyrics, lockScreen: store.lockScreen)
    }

    /// Sets every part. Presentation only: playback carries on untouched.
    @MainActor func apply(to store: AppearanceStore) {
        var theme = ThemeID(stored: theme)
        if theme == .studio {
            if let id = customTheme, store.customThemes.contains(where: { $0.id == id }) {
                store.customThemeID = id
            } else if store.customThemes.isEmpty {
                theme = .system
            }
        }
        store.theme = theme
        store.background = AppBackground(stored: background)
        store.homeStyle = HomeStyle(stored: home)
        store.libraryAppearance = LibraryAppearance(rawValue: library) ?? .standard
        store.playerStyle = PlayerStyle(stored: player)
        store.progress = progress.sanitised()
        store.controlStyle = ControlStyle(rawValue: controls) ?? .default
        store.controlDensity = ControlDensity(rawValue: density) ?? .automatic
        store.miniPlayerStyle = MiniPlayerStyle(rawValue: miniPlayer) ?? .default
        store.artworkPresentation = ArtworkPresentation(rawValue: artwork) ?? .automatic
        store.glassIntensity = GlassIntensity(rawValue: glass) ?? .standard
        if let fonts { store.fonts = fonts.sanitised() }
        if let lyrics { store.lyrics = lyrics.sanitised() }
        if let lockScreen { store.lockScreen = lockScreen.sanitised() }
        store.layoutColors = false
        store.experience = nil
        store.customPackID = id
    }

    /// Whether the store's choices are still this pack's.
    @MainActor func matches(_ store: AppearanceStore) -> Bool {
        var current = CustomPack.capture(store, name: name)
        current.id = id
        current.customTheme = customTheme == nil ? nil : current.customTheme
        // A pack from before the studios leaves fonts and lyrics as they are, so they don't count.
        if fonts == nil { current.fonts = nil }
        if lyrics == nil { current.lyrics = nil }
        if lockScreen == nil { current.lockScreen = nil }
        return current == self
    }

    var summary: String {
        [ThemeID(stored: theme).title, AppBackground(stored: background).title, "Home \(HomeStyle(stored: home).title)",
         "Player \(PlayerStyle(stored: player).title)", progress.style.title, lyrics.map { "Lyrics \($0.layout.title)" }]
            .compactMap { $0 }.joined(separator: " · ")
    }
}

/// The saved packs, under the built-in ones.
struct CustomPacksSection: View {
    @Bindable private var appearance = AppearanceStore.shared
    @State private var editing: CustomPack?
    @State private var name = ""
    @State private var importing = false
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("My packs").font(.inter(20, .medium, relativeTo: .title3))
            Text("Save everything you've set (theme, background, layouts, progress bar, controls, mini player and artwork) as one pack.")
                .font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary)
            ForEach(appearance.customPacks) { pack in
                packCard(pack)
            }
            HStack {
                Button {
                    name = "My Pack \(appearance.customPacks.count + 1)"
                    editing = CustomPack.capture(appearance, name: name)
                } label: {
                    Label("Save current look", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("packs.save")
                Spacer()
                Menu {
                    Button { importing = true } label: { Label("Import from Files", systemImage: "square.and.arrow.down") }
                    Button { paste() } label: { Label("Paste pack", systemImage: "doc.on.clipboard") }
                } label: {
                    Label("Import", systemImage: "square.and.arrow.down")
                }
            }
            if let message { Text(message).font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary) }
        }
        .alert(appearance.customPacks.contains { $0.id == editing?.id } ? "Rename pack" : "Save pack",
               isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            TextField("Name", text: $name)
            Button("Cancel", role: .cancel) { editing = nil }
            Button("Save") {
                if var pack = editing {
                    pack.name = name
                    store(pack.sanitised())
                }
                editing = nil
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result { take { try AppearanceFile.read(url) } } else { message = "That file couldn't be opened." }
        }
    }

    private func packCard(_ pack: CustomPack) -> some View {
        let selected = appearance.customPackID == pack.id && pack.matches(appearance)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(pack.name).font(.inter(17, .medium, relativeTo: .body))
                Text(pack.summary).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer()
            if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint).accessibilityLabel("In use") }
            Menu {
                Button { name = pack.name; editing = pack } label: { Label("Rename", systemImage: "pencil") }
                Button {
                    var updated = CustomPack.capture(appearance, name: pack.name)
                    updated.id = pack.id
                    store(updated)
                } label: { Label("Update to current look", systemImage: "arrow.triangle.2.circlepath") }
                Button { store(pack.duplicated()) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                if let url = AppearanceFile.write(exportData(pack), name: pack.name) {
                    ShareLink(item: url) { Label("Export", systemImage: "square.and.arrow.up") }
                }
                Button(role: .destructive) {
                    appearance.customPacks.removeAll { $0.id == pack.id }
                } label: { Label("Delete", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis.circle").font(.title3).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Actions for \(pack.name)")
        }
        .padding(14)
        .themedCard()
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(Motion.palette) { pack.apply(to: appearance) } }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Use") { pack.apply(to: appearance) }
        .accessibilityIdentifier("packs.custom.\(pack.name)")
    }

    /// A pack exports with the custom theme it uses, so it opens the same elsewhere.
    private func exportData(_ pack: CustomPack) -> Data {
        let themes = appearance.customThemes.filter { $0.id == pack.customTheme }
        return AppearanceArchive.encode(themes: themes, packs: [pack])
    }

    private func store(_ pack: CustomPack) {
        if let i = appearance.customPacks.firstIndex(where: { $0.id == pack.id }) {
            appearance.customPacks[i] = pack
        } else {
            appearance.customPacks.append(pack)
        }
    }

    private func paste() {
        guard let data = UIPasteboard.general.string?.data(using: .utf8) else {
            message = "There's no pack on the clipboard."
            return
        }
        take { try AppearanceArchive.decode(data) }
    }

    private func take(_ read: () throws -> AppearanceArchive) {
        do {
            let archive = try read()
            appearance.customThemes += archive.themes
            appearance.customPacks += archive.packs
            message = archive.packs.isEmpty ? "That file had no packs." : "Imported \(archive.packs.count) pack\(archive.packs.count == 1 ? "" : "s")."
        } catch {
            message = (error as? LocalizedError)?.errorDescription ?? "That file couldn't be read."
        }
    }
}

import BitChordCore
import SwiftUI

/// Terminal Studio: the colours, density, contrast, borders, artwork and scanlines of every
/// terminal layout. It changes only how they look; which ones are in use is chosen in the galleries.
struct TerminalStudioScreen: View {
    @Bindable private var appearance = AppearanceStore.shared

    var body: some View {
        List {
            Section {
                preview
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            Section("Phosphor colour") {
                Picker("Colour", selection: $appearance.terminal.phosphor) {
                    ForEach(TerminalPhosphor.allCases) { Text($0.title).tag($0) }
                }
                .accessibilityIdentifier("terminal.phosphor")
                if appearance.terminal.phosphor == .custom {
                    ColorPicker("Your colour", selection: custom, supportsOpacity: false)
                }
            }
            Section("Screen") {
                choice("Contrast", TerminalContrast.allCases, $appearance.terminal.contrast, \.title)
                choice("Density", TerminalDensity.allCases, $appearance.terminal.density, \.title)
                Picker("Borders", selection: $appearance.terminal.border) {
                    ForEach(TerminalBorder.allCases) { Text($0.title).tag($0) }
                }
                choice("Artwork", TerminalArtwork.allCases, $appearance.terminal.artwork, \.title)
                Toggle("CRT scanlines", isOn: $appearance.terminal.scanlines)
                    .accessibilityIdentifier("terminal.scanlines")
                Toggle("Match colours to Home", isOn: $appearance.terminal.matchesBars)
                    .accessibilityIdentifier("terminal.matchBars")
            }
            Section {
                NavigationLink("Home layout") { HomeLayoutGalleryScreen() }
                NavigationLink("Player layout") { PlayerLayoutGalleryScreen() }
                NavigationLink("Library layout") { LibraryLayoutGalleryScreen() }
                NavigationLink("Mini player") { MiniPlayerStyleScreen() }
                NavigationLink("Themes") { ThemeGalleryScreen() }
            } header: {
                Text("Use it")
            } footer: {
                Text("Each is chosen on its own, so you can pair any Home with any player and theme. Scanlines are still: nothing flickers.")
            }
            Section {
                Button("Reset Terminal Studio") { appearance.terminal = TerminalOptions() }
            }
        }
        .navigationTitle("Terminal Studio")
        .themedCanvas()
        .accessibilityIdentifier("screen.terminalStudio")
    }

    private func choice<T: Hashable & Identifiable>(_ title: String, _ all: [T], _ selection: Binding<T>,
                                                     _ name: KeyPath<T, String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.inter(15, .regular, relativeTo: .subheadline))
            Picker(title, selection: selection) {
                ForEach(all) { Text($0[keyPath: name]).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    private var custom: Binding<Color> {
        Binding {
            (RGB(hexString: appearance.terminal.customHex) ?? RGB(hex: 0xC6FF4D)).color
        } set: { colour in
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            UIColor(colour).getRed(&r, green: &g, blue: &b, alpha: &a)
            func clamp(_ v: CGFloat) -> Double { min(max(Double(v), 0), 1) }
            appearance.terminal.customHex = RGB(r: clamp(r), g: clamp(g), b: clamp(b)).hexString
        }
    }

    /// A few rows drawn exactly as the layouts draw them.
    private var preview: some View {
        let look = appearance.homeStyle.terminalLook ?? .matrix
        let kit = TerminalKit(look, appearance.terminal)
        let samples = [("Night Drive", "Lumen Coast"), ("Paper Satellites", "Ines Vale"), ("Low Tide Signal", "Harbour 9")]
        return TerminalPanel(kit: kit, title: "PREVIEW") {
            VStack(spacing: 0) {
                ForEach(Array(samples.enumerated()), id: \.offset) { position, sample in
                    TerminalRow(kit: kit, number: position + 1,
                                item: ShelfItem(title: sample.0, subtitle: sample.1, thumbnailUrl: nil, videoId: "preview", browseId: nil))
                }
                TerminalSegments(kit: kit, fraction: 0.6).padding(.top, 10)
            }
        }
        .foregroundStyle(kit.ink)
        .padding(14)
        .background(kit.screen)
        .overlay { if kit.options.scanlines { TerminalScanlines() } }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .environment(\.colorScheme, kit.scheme)
    }
}

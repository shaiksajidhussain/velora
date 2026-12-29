import VeloraCore
import SwiftUI

/// The mood chips at the top of Home: the categories Explore lists, and the shelves behind the
/// one that is picked. Picking the same chip again returns to the usual feed.
@MainActor
@Observable
final class HomeMoodModel {
    private(set) var moods: [MoodGenre] = []
    /// Every mood and genre Explore lists, for Home's "Moods & genres" block.
    private(set) var allMoods: [MoodGenre] = []
    private(set) var selected: MoodGenre?
    private(set) var state: LoadState<[HomeShelf]> = .loading

    /// The chips' order. A catalogue naming fewer than three of these (another language) keeps
    /// its own first section instead.
    static let preferred = ["Romance", "Feel good", "Workout", "Party", "Chill",
                            "Energize", "Focus", "Sad", "Sleep", "Commute"]

    static func chips(from sections: [MoodGenreSection]) -> [MoodGenre] {
        let all = sections.flatMap(\.items)
        let named = preferred.compactMap { name in
            all.first { $0.title.caseInsensitiveCompare(name) == .orderedSame }
        }
        return named.count >= 3 ? named : Array((sections.first?.items ?? []).prefix(preferred.count))
    }

    /// A failed lookup leaves Home without chips; the next pull to refresh asks again.
    func loadMoods(_ catalog: BrowseCatalog) async {
        guard moods.isEmpty, let sections = try? await catalog.moodAndGenres() else { return }
        moods = Self.chips(from: sections)
        allMoods = Array(sections.flatMap(\.items).prefix(30))
    }

    func toggle(_ mood: MoodGenre, catalog: BrowseCatalog) {
        guard selected != mood else {
            selected = nil
            return
        }
        selected = mood
        state = .loading
        Task { await loadShelves(catalog) }
    }

    func loadShelves(_ catalog: BrowseCatalog) async {
        guard let mood = selected else { return }
        let next: LoadState<[HomeShelf]>
        do {
            let shelves = try await catalog.moodGenreShelves(browseId: mood.browseId, params: mood.params)
            next = shelves.isEmpty ? .error(L10n.nothingToExplore) : .success(shelves)
        } catch {
            next = .error(BrowseErrorText.friendly(error))
        }
        // Another chip may have been picked while this one loaded.
        guard selected == mood else { return }
        state = next
    }
}

/// The sideways row of chips.
struct HomeMoodChips: View {
    let moods: [MoodGenre]
    let selected: MoodGenre?
    let onPick: (MoodGenre) -> Void

    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        let terminal = TerminalKit.home
        let shape = terminal == nil ? AnyShape(Capsule()) : AnyShape(Rectangle())
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(moods) { mood in
                    let on = mood == selected
                    Button { onPick(mood) } label: {
                        Text(mood.title)
                            .font(terminal?.font(.footnote, .bold) ?? .subheadline.weight(.semibold))
                            .textCase(terminal == nil ? nil : .uppercase)
                            .padding(.horizontal, terminal == nil ? 14 : 12)
                            .frame(minHeight: 34)
                            .foregroundStyle(terminal.map { on ? $0.screen : $0.ink }
                                             ?? (on ? Color.white : Color.primary))
                            .background(shape.fill(terminal.map { on ? $0.accent : Color.clear }
                                                   ?? (on ? theme.accentColor : Color.primary.opacity(0.1))))
                            .overlay {
                                if let terminal, !on { Rectangle().strokeBorder(terminal.faint, lineWidth: 1) }
                            }
                            .contentShape(shape)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityIdentifier("home.mood.\(mood.title)")
                }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .padding(.vertical, 8)
        .sensoryFeedback(.selection, trigger: selected)
    }
}

/// Metrolist's "Moods & genres" block in the Home list: every mood and genre as a pill, two rows that
/// scroll sideways; a tap opens that mood's page.
struct HomeMoodsGenres: View {
    let moods: [MoodGenre]
    let onOpen: (MoodGenre) -> Void

    private static let rows = [GridItem(.fixed(46), spacing: 10), GridItem(.fixed(46), spacing: 10)]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BrowseSectionHeader(title: "Moods & genres")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHGrid(rows: Self.rows, spacing: 10) {
                    ForEach(moods) { mood in
                        Button { onOpen(mood) } label: {
                            HStack(spacing: 8) {
                                Circle().fill(MoodColor.color(for: mood.title)).frame(width: 10, height: 10)
                                Text(mood.title)
                                    .font(.inter(15, .medium, relativeTo: .body))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 16)
                            .frame(height: 46)
                            .background(Capsule().fill(Color.primary.opacity(0.1)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
        }
        .padding(.bottom, BrowseMetrics.shelfBottom)
        .accessibilityIdentifier("home.moodsGenres")
    }
}

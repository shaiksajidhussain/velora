import VeloraCore
import InnerTube
import PlaybackQueue
import SwiftUI
import Theming

// Ports ui/screens/MixesScreen.kt, Android's Radio tab: YouTube Music's "Mixed for you" cards
// laid out as stations. The page is one flat list, sorted into three kinds by name: the named
// mixes as square tiles, the listener's own mixes as large cards, and a shelf per mood.

/// The "Mixed for you" cards sorted into the page's three kinds.
struct MixSections: Equatable {
    struct Mood: Equatable, Identifiable {
        var name: String
        var items: [ShelfItem]
        var id: String { name.lowercased() }
    }

    var stations: [ShelfItem] = []
    var yours: [ShelfItem] = []
    var moods: [Mood] = []

    var isEmpty: Bool { stations.isEmpty && yours.isEmpty && moods.isEmpty }

    /// The named mixes, lower-case, in the order the tiles show them.
    private static let signature = ["my supermix", "discover mix", "new release mix", "replay mix", "archive mix", "liked music"]

    /// Titles are read as English ones; in another language a mood's mixes fall under Your Mixes.
    init(_ mixes: [ShelfItem]) {
        var seen: Set<String> = []
        var ranked: [(Int, ShelfItem)] = []
        var moodNames: [String] = []
        var members: [String: (name: String, items: [(Int, ShelfItem)])] = [:]
        func addMood(_ name: String, _ order: Int, _ item: ShelfItem) {
            let key = name.lowercased()
            if members[key] == nil {
                members[key] = (name, [])
                moodNames.append(key)
            }
            members[key]?.items.append((order, item))
        }
        for item in mixes where seen.insert(item.browseId ?? item.title).inserted {
            let title = item.title.trimmingCharacters(in: .whitespaces)
            if let rank = Self.signature.firstIndex(of: title.lowercased()) {
                ranked.append((rank, item))
            } else if let match = title.wholeMatch(of: #/(?i)(.+?)\s+supermix/#) {
                // A mood's Supermix leads its row.
                addMood(String(match.1), 0, item)
            } else if let match = title.wholeMatch(of: #/(?i)(.+?)\s+mix\s*(\d+)/#), match.1.lowercased() != "my" {
                addMood(String(match.1), Int(match.2) ?? 0, item)
            } else {
                yours.append(item)
            }
        }
        stations = ranked.sorted { $0.0 < $1.0 }.map(\.1)
        moods = moodNames.map { key in
            let mood = members[key]!
            return Mood(name: mood.name, items: mood.items.sorted { $0.0 < $1.0 }.map(\.1))
        }
    }
}

@MainActor
@Observable
final class RadioModel {
    enum State: Equatable {
        case loading
        case success(MixSections)
        case failed(String)
    }

    private(set) var state: State = .loading
    /// Prism's New tab, folded in: the new releases and the charts, below the mixes.
    private(set) var newShelves: [HomeShelf] = []
    private var listener: String?

    /// Loads the new-release and chart shelves once; they need no account.
    func loadNew(_ repository: YTMusicRepository, force: Bool = false) async {
        guard force || newShelves.isEmpty else { return }
        var found: [HomeShelf] = []
        var titles: Set<String> = []
        for browseId in YTMusicRepository.homeSupplementBrowseIds {
            guard let shelves = try? await repository.homeSupplement(browseId: browseId) else { continue }
            for shelf in shelves where !shelf.items.isEmpty && titles.insert(shelf.title.lowercased()).inserted {
                found.append(shelf)
            }
        }
        if !found.isEmpty { newShelves = found }
    }

    /// Loads once per listener; `force` (pull to refresh) loads again.
    func load(_ repository: YTMusicRepository, listener: String?, force: Bool = false) async {
        if self.listener != listener { state = .loading }
        if case .success = state, !force { return }
        self.listener = listener
        do {
            let mixes = try await repository.shelfItems(browseId: "FEmusic_mixed_for_you")
            // Another listener may have signed in while this was loading.
            guard self.listener == listener else { return }
            state = .success(MixSections(mixes))
        } catch {
            guard self.listener == listener else { return }
            // A failed refresh keeps what is already shown.
            if case .success = state { return }
            state = .failed("Couldn't load your mixes")
        }
    }
}

struct RadioScreen: View {
    @Environment(AppModel.self) private var model
    @State private var radio = RadioModel()

    var body: some View {
        radioBody
            // Radio scrolls without the Home scroll animations: they made it lag.
            .environment(\.homeScrollAnimates, false)
    }

    private var radioBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Every mix is made from an account's listening; signed out there is only the way in.
                if !model.accounts.isSignedIn {
                    SignInBanner { model.router.present(.googleSignIn) }
                } else {
                    switch radio.state {
                    case .loading:
                        VStack(spacing: 24) { ShelfSkeleton(); ShelfSkeleton() }.padding(.top, 16)
                    case .failed(let message):
                        BrowseMessage(message: message, actionTitle: L10n.retry) { Task { await load(force: true) } }
                    case .success(let sections):
                        content(sections)
                    }
                }
                newSection
            }
            .padding(.bottom, 16)
        }
        .refreshable { await load(force: true) }
        .navigationTitle("Radio")
        .navigationBarTitleDisplayMode(.large)
        .task(id: model.accounts.listenerKey) { await load() }
        .task {
            let (radio, repository) = (radio, model.repository)
            await Task { await radio.loadNew(repository) }.value
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.radio")
    }

    /// Prism's New tab: new albums and singles, charts and the rest, as cover rows.
    @ViewBuilder
    private var newSection: some View {
        if !radio.newShelves.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                BrowseSectionHeader(title: "New")
                ForEach(radio.newShelves, id: \.title) { shelf in
                    if shelf.isVideoShelf {
                        VStack(alignment: .leading, spacing: 0) {
                            ShowcaseShelfHeader(style: .prism, shelf: shelf)
                            VideoCardsRow(items: shelf.items, onOpen: open, onMenu: menu)
                        }
                        .padding(.bottom, BrowseMetrics.shelfBottom)
                    } else {
                        PrismShelfRow(style: .prism, shelf: shelf, index: 1, width: UIScreen.main.bounds.width, onOpen: open, onMenu: menu)
                    }
                }
            }
            .padding(.top, 6)
        }
    }

    private func load(force: Bool = false) async {
        guard model.accounts.isSignedIn else { return }
        let (radio, repository, listener) = (radio, model.repository, model.accounts.listenerKey)
        // Unstructured, so leaving the tab mid-load can't strand the spinner.
        await Task {
            await radio.load(repository, listener: listener, force: force)
            if force { await radio.loadNew(repository, force: true) }
        }.value
    }

    @ViewBuilder
    private func content(_ sections: MixSections) -> some View {
        if sections.isEmpty {
            BrowseMessage(message: "No mixes yet. Play some music and they'll appear here.")
        } else {
            LazyVStack(alignment: .leading, spacing: 0) {
                let hidden = HiddenPicks.shared
                let stations = hidden.visible(sections.stations)
                let yours = hidden.visible(sections.yours)
                if let lead = stations.first { radioHero(lead) }
                if stations.count > 1 { stationRow(Array(stations.dropFirst())) }
                if !yours.isEmpty { yourMixes(yours) }
                ForEach(sections.moods) { mood in
                    let items = hidden.visible(mood.items)
                    if !items.isEmpty {
                        HomeShelfRow(shelf: HomeShelf(title: mood.name, items: items), onOpen: open, onMenu: menu)
                    }
                }
            }
        }
    }

    /// The first station (My Supermix) as one big "on air" card.
    private func radioHero(_ item: ShelfItem) -> some View {
        RadioHeroCard(item: item)
            .cardGestures(item: item, sideways: false, onOpen: open, onMenu: menu)
            .padding(.horizontal, BrowseMetrics.gutter)
            .padding(.top, 6)
            .padding(.bottom, 26)
    }

    /// The other named stations as a sideways row of blob cards with a glass label.
    private func stationRow(_ items: [ShelfItem]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            BrowseSectionHeader(title: "Stations")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        RadioStationCard(item: item).cardGestures(item: item, sideways: false, onOpen: open, onMenu: menu)
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
        }
        .padding(.bottom, 26)
    }

    private func yourMixes(_ items: [ShelfItem]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            BrowseSectionHeader(title: "Your Mixes")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        MixFeatureCard(item: item).cardGestures(item: item, onOpen: open, onMenu: menu)
                    }
                }
                .padding(.horizontal, BrowseMetrics.gutter)
            }
            .scrollClipDisabled()
        }
        .padding(.bottom, 26)
    }

    private func open(_ item: ShelfItem) {
        BrowseNavigator(app: model).openCard(item, source: QueueSource(title: item.title, type: .home))
    }

    private func menu(_ item: ShelfItem) {
        BrowseNavigator(app: model).openCardMenu(item)
    }
}

/// The lead station: a wide Prism blob with an ON AIR tag, the station's name and a play disc.
private struct RadioHeroCard: View {
    let item: ShelfItem

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        PrismFluid(title: item.title, animated: false)
            .frame(height: 210)
            .overlay(LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .center, endPoint: .bottom))
            .overlay(alignment: .topLeading) {
                HStack(spacing: 6) {
                    Circle().fill(.red).frame(width: 7, height: 7)
                    Text("ON AIR").font(.inter(11, .semibold, relativeTo: .caption)).tracking(1.2)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(.ultraThinMaterial.opacity(0.9), in: Capsule())
                .padding(16)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.inter(28, .bold, relativeTo: .title))
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    Text("Endless radio, made from your listening")
                        .font(.inter(13, .regular, relativeTo: .footnote))
                        .opacity(0.85)
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
                .padding(18)
                .padding(.trailing, 64)
            }
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "play.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(.ultraThinMaterial.opacity(0.9), in: Circle())
                    .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.75))
                    .padding(16)
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 0.75))
            .contentShape(shape)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.title)
    }
}

/// A station in the sideways row: a still Prism blob with a frosted label along the bottom.
private struct RadioStationCard: View {
    let item: ShelfItem

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        PrismFluid(title: item.title, animated: false)
            .frame(width: 168, height: 168)
            .overlay(alignment: .bottom) {
                HStack(spacing: 8) {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 14, weight: .semibold))
                    Text(item.title)
                        .font(.inter(14, .semibold, relativeTo: .body))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(.ultraThinMaterial.opacity(0.9), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.3), lineWidth: 0.75))
                .padding(8)
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(.white.opacity(0.14), lineWidth: 0.75))
            .contentShape(shape)
            .accessibilityLabel(item.title)
    }
}

/// A named mix as a station: the same glowing, drifting blob as a Prism mix card, its name over it.
private struct StationTile: View {
    let item: ShelfItem

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        PrismFluid(title: item.title, animated: false)
            .aspectRatio(1, contentMode: .fit)
            .overlay(LinearGradient(colors: [.clear, .black.opacity(0.28)], startPoint: .center, endPoint: .bottom))
            .overlay {
                VStack(spacing: 0) {
                    Text("Music").font(.inter(10, .medium, relativeTo: .body)).opacity(0.9)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(8)
                    Spacer(minLength: 0)
                    Text(item.title)
                        .font(.inter(15, .semibold, relativeTo: .body))
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 8).padding(.bottom, 9)
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
            }
            .clipShape(shape)
            .contentShape(shape)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.title)
            .accessibilityAddTraits(.isButton)
    }
}

/// A large card with its caption on a band tinted from its own cover.
private struct MixFeatureCard: View {
    let item: ShelfItem
    @State private var tint = ArtworkTintModel(cache: .shared)

    private static let width: CGFloat = 240

    var body: some View {
        let url = Artwork.resized(item.thumbnailUrl, to: ArtworkSize.header).flatMap(URL.init(string:))
        let palette = tint.palette(for: url, scheme: .dark)
        VStack(alignment: .leading, spacing: 0) {
            CroppedArtwork(raw: item.thumbnailUrl, pixels: ArtworkSize.header, width: Self.width, cornerRadius: 0)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.inter(17, .medium, relativeTo: .body))
                    .foregroundStyle(palette.onBackground.color)
                    .lineLimit(1)
                Text(ShelfLocalization.cardSubtitle(item.subtitle))
                    .font(.inter(15, .regular, relativeTo: .subheadline))
                    .foregroundStyle(palette.onBackgroundVariant.color)
                    // Two lines held, so every card in the row stands the same height.
                    .lineLimit(2, reservesSpace: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .frame(width: Self.width, alignment: .leading)
        .background(palette.wash.color)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .task(id: url) { await tint.load(url, artPixels: ArtworkSize.header) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

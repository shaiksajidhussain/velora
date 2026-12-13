import BitChordCore
import InnerTube
import SwiftUI

// Dot Matrix Home: a greeting, a mix in focus beside Liked Songs and Downloads, then rows of covers,
// in grey with one red accent.

extension EnvironmentValues {
    /// The feed's Recents shelf, for the Dot Matrix opening to draw as its own row.
    @Entry var homeRecentShelf: HomeShelf?
    /// The feed's daily mixes, for the Dot Matrix hero.
    @Entry var homeMixShelf: HomeShelf?
}

/// The dot lettering where it can spell the words and stays readable, plain bold type otherwise.
private struct DotTitle: View {
    let text: String
    var height: CGFloat

    var body: some View {
        if DotText.canDraw(text), text.count <= 18 {
            DotText(text: text, height: height)
        } else {
            Text(text).font(.system(size: height * 1.15, weight: .bold)).lineLimit(1)
                .accessibilityLabel(text)
        }
    }
}

/// The category row in the mood chips' place: For You and the moods filter the feed, the rest open
/// their own page.
struct DotHomeChips: View {
    let moods: [MoodGenre]
    let selected: MoodGenre?
    let onPick: (MoodGenre) -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("For You", on: selected == nil) { if let selected { onPick(selected) } }
                ForEach(moods) { mood in
                    chip(LocalizedStringKey(mood.title), on: mood == selected) { onPick(mood) }
                        .accessibilityIdentifier("home.mood.\(mood.title)")
                }
                chip("Mixes") { model.router.select(.radio) }
                chip("Playlists") { library("Playlists") }
                chip("Artists") { library("Artists") }
                chip("Albums") { library("Albums") }
                chip("Genres") { model.router.select(.explore) }
            }
            .padding(.horizontal, BrowseMetrics.gutter)
        }
        .padding(.vertical, 8)
    }

    private func library(_ shelf: String) {
        guard model.accounts.isSignedIn else { return model.router.select(.library) }
        model.router.open(.libraryShowAll(browseId: LibraryShelves.keyPrefix + shelf, title: localizedLibraryShelfTitle(shelf)))
    }

    private func chip(_ title: LocalizedStringKey, on: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16)
                .frame(minHeight: 34)
                .foregroundStyle(on ? Color(uiColor: .systemBackground) : Color.primary)
                .background(Capsule().fill(on ? Color.primary : Color.clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// "Good Evening" in dots, over the line the app signs itself with.
struct DotGreeting: View {
    var body: some View {
        let hour = Calendar.current.component(.hour, from: .now)
        VStack(alignment: .leading, spacing: 6) {
            DotText(text: "Good \(DaylightSky.partOfDay(hour: hour).capitalized)", height: 30)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .bottom) {
                Text("Your music, your style.").font(.subheadline).foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Canvas { canvas, size in
                    let heights = [1, 1, 2, 4, 2, 3, 6, 4, 4, 4, 2, 1, 1]
                    for (column, dots) in heights.enumerated() {
                        for row in 0..<dots {
                            let y = size.height / 2 + (CGFloat(row) - CGFloat(dots - 1) / 2) * 5
                            canvas.fill(Path(ellipseIn: CGRect(x: CGFloat(column) * 8, y: y - 1.5, width: 3, height: 3)), with: .foreground)
                        }
                    }
                }
                .frame(width: 99, height: 30)
                .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, 4)
        .padding(.bottom, 8)
    }
}

/// The opening: a mix in focus beside the two doors, then the lead shelf and Recently Played as
/// rows of covers.
struct DotHomeOpening: View {
    let shelf: HomeShelf
    let width: CGFloat
    let onOpen: (ShelfItem) -> Void
    var onMenu: ((ShelfItem) -> Void)?

    static let heroCount = 5

    @Environment(AppModel.self) private var model
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.homeLikedShelf) private var liked
    @Environment(\.homeRecentShelf) private var recents
    @Environment(\.homeMixShelf) private var mixes
    @State private var downloads: Int?

    private var inner: CGFloat { max(width - BrowseMetrics.gutter * 2, 200) }
    private var heroWidth: CGFloat { ((inner - 10) * 0.56).rounded(.down) }
    /// The daily mixes where the feed has them; otherwise the lead shelf opens the page.
    private var heroes: [ShelfItem] { Array((mixes ?? shelf).items.prefix(Self.heroCount)) }
    private var covers: [ShelfItem] { mixes == nil ? Array(shelf.items.dropFirst(Self.heroCount)) : shelf.items }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                hero
                doors
            }
            .frame(height: 220)
            jam
        }
        .padding(.horizontal, BrowseMetrics.gutter)
        .padding(.top, 6)
        .padding(.bottom, 24)
        .task { downloads = model.downloadLibrary.songs(includeImported: false).count }
        if !covers.isEmpty {
            coverRow(Text(verbatim: ShelfLocalization.title(shelf.title)), title: ShelfLocalization.title(shelf.title),
                     items: covers, more: shelf.moreBrowseId.map { id in
                         { model.router.open(.libraryShowAll(browseId: id, title: ShelfLocalization.title(shelf.title))) }
                     })
        }
        if let recents, !recents.items.isEmpty {
            coverRow(Text("Recently Played"), title: String(localized: "Recently Played"), items: recents.items) {
                model.router.open(.history)
            }
        }
    }

    // MARK: Hero

    private var hero: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                ForEach(Array(heroes.enumerated()), id: \.offset) { _, item in
                    heroPage(item).frame(width: heroWidth, height: 220)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .frame(width: heroWidth)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func heroPage(_ item: ShelfItem) -> some View {
        LineCover(line: .dot, url: item.thumbnailUrl, corner: 0, pixels: ArtworkSize.header)
            .overlay {
                LinearGradient(colors: [.clear, .black.opacity(0.88)], startPoint: .center, endPoint: .bottom)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Spacer()
                        Button { onOpen(item) } label: {
                            Image(systemName: "play.fill").font(.body).foregroundStyle(.black)
                                .frame(width: 42, height: 42)
                                .background(Circle().fill(.white))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Play \(item.title)")
                    }
                    DotTitle(text: item.title, height: 17)
                    Text(item.subtitle).font(.caption).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                }
                .foregroundStyle(.white)
                .padding(14)
            }
            .contentShape(Rectangle())
            .cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("heroCard")
    }

    // MARK: Doors

    private var doors: some View {
        // The liked shelf stops at twenty, so a full one only says "at least".
        let likedCount = liked.map { $0.items.count >= 20 ? "20+" : "\($0.items.count)" }
        return VStack(spacing: 10) {
            door("♡", "Liked Songs", detail: likedCount.map { Text("\($0) tracks") } ?? Text(verbatim: " ")) {
                model.router.open(AppRoute.browse(YTMusicRepository.likedMusicBrowseId))
            }
            door(nil, "Downloads", detail: downloads.map { Text("\($0) tracks") } ?? Text(verbatim: " ")) {
                model.router.open(.downloads)
            }
        }
    }

    private func door(_ dots: String?, _ title: LocalizedStringKey, detail: Text, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Group {
                    if let dots {
                        DotText(text: dots, height: 26)
                    } else {
                        Image(systemName: "arrow.down.to.line").font(.system(size: 22, weight: .light))
                    }
                }
                .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                    detail.font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .lineSurface(.dot, radius: 16)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.14), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    /// Only while there is a Jam to go back to.
    @ViewBuilder
    private var jam: some View {
        let party = model.listenTogether.state
        if party.inParty {
            Button { model.router.open(.listenTogether) } label: {
                HStack(spacing: 8) {
                    Image(systemName: "person.2")
                    Text("Jam").font(.subheadline.weight(.semibold))
                    Text("Live").font(.caption2.weight(.bold)).foregroundStyle(theme.onAccent)
                        .padding(.horizontal, 6).background(Capsule().fill(theme.accentColor))
                    Spacer()
                    Text("\(party.members.count) online").font(.caption).foregroundStyle(.secondary)
                }
                .padding(14)
                .lineSurface(.dot, radius: 16)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Cover rows

    private func coverRow(_ heading: Text, title: String, items: [ShelfItem], more: (() -> Void)?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Button { more?() } label: {
                HStack {
                    if DotText.canDraw(title), title.count <= 26 {
                        DotText(text: title, height: 18)
                    } else {
                        heading.font(.title3.weight(.bold)).lineLimit(1)
                    }
                    Spacer()
                    if more != nil { Image(systemName: "chevron.right").font(.subheadline.weight(.semibold)) }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .allowsHitTesting(more != nil)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, BrowseMetrics.gutter)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(Array(items.prefix(20).enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: 4) {
                            LineCover(line: .dot, url: item.thumbnailUrl, corner: 14)
                                .frame(width: 104, height: 104)
                                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.16), lineWidth: 1))
                            Text(item.title).font(.footnote.weight(.semibold)).lineLimit(1)
                            Text(item.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .frame(width: 104)
                        .contentShape(Rectangle())
                        .cardGestures(item: item, onOpen: onOpen, onMenu: onMenu)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityIdentifier("shelfCard")
                    }
                }
            }
            .contentMargins(.horizontal, BrowseMetrics.gutter, for: .scrollContent)
        }
        .padding(.bottom, 22)
    }
}

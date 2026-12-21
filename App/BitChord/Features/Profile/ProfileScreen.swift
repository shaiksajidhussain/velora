import BitChordCore
import Charts
import InnerTube
import Replay
import SwiftUI
import Theming

// Profile (restored from the original VELORA ProfileView, on this app's components): who you are,
// your listening as a dashboard, and every way to make the app yours. The statistics are the
// Replay recorder's own numbers for this device — nothing is sampled, estimated or shown as a
// placeholder: with nothing recorded, the page says so.

@MainActor
@Observable
final class ProfileModel {
    var period: ReplayPeriod = .thisYear
    private(set) var summary: ReplaySummary?
    private(set) var dashboard: ListeningDashboard?
    /// From the account, not this device; nil until it has answered, or signed out.
    private(set) var history: HistoryStats?

    func loadHistory(_ repository: YTMusicRepository, signedIn: Bool) async {
        guard signedIn else { history = nil; return }
        // A failed refresh keeps what is already shown.
        if let days = try? await repository.historyDays() { history = HistoryStats(days: days) }
    }

    func load(stats: ReplayListeningStats) async {
        let period = period
        let result = await Task.detached(priority: .userInitiated) {
            (stats.summary(for: period), ListeningDashboard(buckets: stats.exportAll()))
        }.value
        summary = result.0
        dashboard = result.1
    }
}

struct ProfileScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.appearanceTheme) private var theme
    @State private var profile = ProfileModel()

    private var store: CollectionsStore { CollectionsStore.shared(for: model) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                identity
                Picker("Period", selection: $profile.period) {
                    ForEach(ReplayPeriod.allCases, id: \.self) { Text(ReplayText.chip($0)).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, Space.inset)
                .accessibilityIdentifier("profile.period")
                if let summary = profile.summary, let dashboard = profile.dashboard {
                    if summary.totalMs == 0 && dashboard.isEmpty {
                        // Straight after a reinstall the account's history is all there is.
                        if profile.history?.isEmpty != false { emptyState }
                    } else {
                        StatsHeroBlock(summary: summary, dashboard: dashboard, accent: theme.accentColor)
                        HeatmapBlock(dashboard: dashboard, accent: theme.accentColor)
                        if summary.hourOfDay.contains(where: { $0 > 0 }) {
                            HourBlock(hours: summary.hourOfDay, accent: theme.accentColor)
                        }
                        if !summary.artists.isEmpty { TopArtistsBlock(artists: Array(summary.artists.prefix(8))) }
                        if !summary.songs.isEmpty { TopSongsBlock(songs: Array(summary.songs.prefix(5))) }
                    }
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.vertical, 40)
                }
                if let history = profile.history, !history.isEmpty {
                    HistoryStatsBlock(stats: history, accent: theme.accentColor)
                }
                MakeItYoursBlock()
                Text("Statistics come from what this app recorded on this device: a song counts once it has played long enough to count as a play. The YouTube Music history section is read from your account, and its listening time is an estimate.")
                    .font(.inter(13, .regular, relativeTo: .footnote))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, Space.inset)
            }
            .padding(.vertical, 8)
            .padding(.bottom, 30)
        }
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.large)
        .task(id: profile.period) { await profile.load(stats: model.replayStats) }
        .task(id: model.accounts.listenerKey) {
            await profile.loadHistory(model.repository, signedIn: model.accounts.isSignedIn)
        }
        .refreshable {
            await profile.load(stats: model.replayStats)
            await profile.loadHistory(model.repository, signedIn: model.accounts.isSignedIn)
        }
        .accessibilityIdentifier("screen.profile")
    }

    private var identity: some View {
        let signedIn = store.service.isSignedIn
        let name = store.service.accountName
        return HStack(spacing: 14) {
            Image(systemName: "person.crop.circle.fill")
                .font(.system(size: 52))
                .foregroundStyle(theme.accentColor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(signedIn && !name.isEmpty ? name : "Not signed in")
                    .displayFont(24, weight: .semibold)
                Text(signedIn ? "YouTube Music account" : "Listening is still recorded on this device.")
                    .font(.inter(13, .regular, relativeTo: .footnote))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Space.inset)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("profile.identity")
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "waveform").font(.largeTitle).foregroundStyle(theme.accentColor)
            Text("Nothing recorded yet").font(.inter(20, .medium, relativeTo: .title3))
            Text("Play some music. Your minutes, streaks, top artists and listening hours appear here as they are recorded.")
                .font(.inter(16, .regular, relativeTo: .callout))
                .foregroundStyle(.secondary)
        }
        .padding(Space.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .themedCard()
        .padding(.horizontal, Space.inset)
        .accessibilityIdentifier("profile.empty")
    }
}

// MARK: - Blocks

private struct BlockHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.inter(20, .semibold, relativeTo: .title3)).accessibilityAddTraits(.isHeader)
            if let subtitle { Text(subtitle).font(.inter(13, .regular, relativeTo: .footnote)).foregroundStyle(.secondary) }
        }
        .padding(.horizontal, Space.inset)
    }
}

private struct StatsHeroBlock: View {
    let summary: ReplaySummary
    let dashboard: ListeningDashboard
    let accent: Color
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(summary.minutes.formatted())
                    .displayFont(68, weight: .medium)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("minutes").font(.inter(20, .medium, relativeTo: .title3)).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("profile.minutes")
            let grid = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
            LazyVGrid(columns: typeSize >= .xxLarge ? [GridItem(.flexible())] : grid, spacing: 10) {
                tile("play.circle", summary.totalPlays.formatted(), summary.totalPlays == 1 ? "play" : "plays")
                tile("music.note", summary.distinctSongs.formatted(), summary.distinctSongs == 1 ? "song" : "songs")
                tile("flame", "\(dashboard.currentStreak)", dashboard.currentStreak == 1 ? "day streak" : "days streak")
                tile("trophy", "\(dashboard.longestStreak)", "best streak")
                tile("person.2", summary.distinctArtists.formatted(), summary.distinctArtists == 1 ? "artist" : "artists")
                tile("calendar", dashboard.activeDays.formatted(), dashboard.activeDays == 1 ? "day listened" : "days listened")
            }
            if let hour = summary.peakHour {
                Text(rhythm(hour)).displayFont(22).foregroundStyle(.primary.opacity(0.85))
            }
        }
        .padding(.horizontal, Space.inset)
    }

    private func tile(_ symbol: String, _ value: String, _ label: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).foregroundStyle(accent).frame(width: 22)
            VStack(alignment: .leading, spacing: 0) {
                Text(value).font(.inter(17, .medium, relativeTo: .body).monospacedDigit())
                Text(label).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .themedCard(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func rhythm(_ hour: Int) -> String {
        switch hour {
        case 5..<12: "Mostly a morning listener"
        case 12..<17: "Mostly an afternoon listener"
        case 17..<22: "Mostly an evening listener"
        default: "Mostly a late-night listener"
        }
    }
}

/// Eighteen weeks of listening, a column per week, a cell per day, shaded by time played.
private struct HeatmapBlock: View {
    let dashboard: ListeningDashboard
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            BlockHeader(title: "Listening heatmap", subtitle: "Time played per day, last 18 weeks")
            let weeks = stride(from: 0, to: dashboard.days.count, by: 7).map { Array(dashboard.days[$0..<min($0 + 7, dashboard.days.count)]) }
            HStack(alignment: .top, spacing: 4) {
                ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                    VStack(spacing: 4) {
                        ForEach(week, id: \.date) { day in
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(shade(dashboard.level(day)))
                                .aspectRatio(1, contentMode: .fit)
                        }
                        if week.count < 7 { Spacer(minLength: 0) }
                    }
                }
            }
            .padding(.horizontal, Space.inset)
            HStack(spacing: 4) {
                Text("Less").font(.inter(11, .regular, relativeTo: .caption2)).foregroundStyle(.secondary)
                ForEach(0..<5, id: \.self) { level in
                    RoundedRectangle(cornerRadius: 2).fill(shade(level)).frame(width: 11, height: 11)
                }
                Text("More").font(.inter(11, .regular, relativeTo: .caption2)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, Space.inset)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Listening heatmap, last 18 weeks")
        .accessibilityValue("\(dashboard.days.filter { $0.ms > 0 }.count) days with listening")
        .accessibilityIdentifier("profile.heatmap")
    }

    private func shade(_ level: Int) -> Color {
        level == 0 ? Color.primary.opacity(0.08) : accent.opacity([0, 0.3, 0.5, 0.75, 1][level])
    }
}

private struct HourBlock: View {
    let hours: [Int64]
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            BlockHeader(title: "Around the clock", subtitle: "Minutes by hour of day")
            Chart(Array(hours.enumerated()), id: \.offset) { hour, ms in
                BarMark(x: .value("Hour", hour), y: .value("Minutes", Double(ms) / 60_000), width: .ratio(0.7))
                    .foregroundStyle(accent.gradient)
                    .clipShape(.rect(cornerRadius: 3))
            }
            .chartXAxis { AxisMarks(values: [0, 6, 12, 18, 23]) { AxisValueLabel() } }
            .chartYAxis { AxisMarks(position: .leading) { AxisGridLine().foregroundStyle(.secondary.opacity(0.2)); AxisValueLabel() } }
            .frame(height: 140)
            .padding(.horizontal, Space.inset)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Minutes listened by hour of day")
        }
    }
}

private struct TopArtistsBlock: View {
    let artists: [ReplayRankedEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            BlockHeader(title: "Top artists")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 16) {
                    ForEach(Array(artists.enumerated()), id: \.offset) { rank, artist in
                        VStack(spacing: 6) {
                            ArtworkImage(artist.artworkUrl, pixels: ArtworkSize.card, cornerRadius: 0)
                                .frame(width: rank == 0 ? 110 : 84, height: rank == 0 ? 110 : 84)
                                .clipShape(Circle())
                            Text("\(rank + 1). \(artist.title)").font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(1)
                            Text(artist.plays == 1 ? "1 play" : "\(artist.plays) plays").font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary)
                        }
                        .frame(width: 110)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, Space.inset)
            }
            .scrollClipDisabled()
        }
        .accessibilityIdentifier("profile.topArtists")
    }
}

private struct TopSongsBlock: View {
    let songs: [ReplayRankedSong]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            BlockHeader(title: "Top songs")
            VStack(spacing: 0) {
                ForEach(Array(songs.enumerated()), id: \.offset) { rank, entry in
                    HStack(spacing: 12) {
                        Text("\(rank + 1)").displayFont(22, weight: .semibold).frame(width: 26)
                        ArtworkImage(entry.song.thumbnailUrl, pixels: ArtworkSize.row, cornerRadius: 6).frame(width: 46, height: 46)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.song.title).font(.inter(15, .medium, relativeTo: .subheadline)).lineLimit(1)
                            Text(entry.song.artist).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Text(entry.plays == 1 ? "1 play" : "\(entry.plays) plays").font(.inter(12, .regular, relativeTo: .caption).monospacedDigit()).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, Space.inset)
        }
        .accessibilityIdentifier("profile.topSongs")
    }
}

/// "Make it yours": the studio and every gallery, each showing what is chosen now.
private struct MakeItYoursBlock: View {
    @Bindable private var appearance = AppearanceStore.shared
    @Environment(\.appearanceTheme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            BlockHeader(title: "Make it yours", subtitle: "Theme, background and each layout are set independently.")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                tile("Visual Studio", appearance.experience?.title ?? "Everything", "wand.and.stars", "profile.studio") { VisualStudioScreen() }
                tile("Experience Packs", ExperiencePack.allCases.first { $0.matches(appearance) }?.title ?? "None", "square.stack.3d.up", "profile.packs") { ExperiencePackGalleryScreen() }
                tile("Theme", appearance.theme.title, "paintpalette", "profile.themes") { ThemeGalleryScreen() }
                tile("Background", appearance.background.title, appearance.background.symbol, "profile.backgrounds") { BackgroundGalleryScreen() }
                tile("Home", appearance.homeStyle.title, appearance.homeStyle.symbol, "profile.home") { HomeLayoutGalleryScreen() }
                tile("Library", appearance.libraryAppearance.title, appearance.libraryAppearance.symbol, "profile.library") { LibraryLayoutGalleryScreen() }
                tile("Now Playing", appearance.playerStyle.title, appearance.playerStyle.symbol, "profile.player") { PlayerLayoutGalleryScreen() }
            }
            .padding(.horizontal, Space.inset)
        }
    }

    private func tile<Destination: View>(_ title: String, _ value: String, _ symbol: String, _ id: String,
                                         @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink(destination: destination) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: symbol).font(.title3).foregroundStyle(theme.accentColor)
                Text(title).font(.inter(15, .medium, relativeTo: .subheadline)).foregroundStyle(.primary)
                Text(value).font(.inter(12, .regular, relativeTo: .caption)).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .themedCard(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

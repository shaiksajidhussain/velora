import AppIntents
import WidgetKit

/// The background a Home Screen widget draws, chosen per widget under "Edit Widget".
enum WidgetLook: String, AppEnum {
    /// The song's album art (or the plain dark face), whatever design the app is using.
    case cover
    /// The app's own design: Dot Matrix or Neo Brutalism when one of them is on.
    case theme

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Look"
    static let caseDisplayRepresentations: [WidgetLook: DisplayRepresentation] = [
        .cover: "Album art",
        .theme: "App theme",
    ]

    var style: WidgetStyle {
        let published = WidgetStore.style
        return self == .cover && published.line != nil ? .plain : published
    }
}

struct WidgetLookIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Widget look"

    @Parameter(title: "Look", default: .cover)
    var look: WidgetLook
}

struct LookNowPlayingProvider: AppIntentTimelineProvider {
    private let base = NowPlayingProvider()

    func placeholder(in context: Context) -> NowPlayingEntry { base.placeholder(in: context) }

    func snapshot(for configuration: WidgetLookIntent, in context: Context) async -> NowPlayingEntry {
        var entry = base.current()
        // The gallery shows the stand-in track until something has actually played.
        if context.isPreview, entry.snapshot == nil { entry = base.placeholder(in: context) }
        entry.style = configuration.look.style
        return entry
    }

    func timeline(for configuration: WidgetLookIntent, in context: Context) async -> Timeline<NowPlayingEntry> {
        var entry = base.current()
        entry.style = configuration.look.style
        return Timeline(entries: [entry], policy: .never)
    }
}

struct LookLibraryProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> LibraryEntry { LibraryEntry(date: .now) }

    func snapshot(for configuration: WidgetLookIntent, in context: Context) async -> LibraryEntry {
        LibraryEntry(date: .now, style: configuration.look.style)
    }

    /// The app reloads on a change; the one thing that changes without it is the month turning over.
    func timeline(for configuration: WidgetLookIntent, in context: Context) async -> Timeline<LibraryEntry> {
        let nextMonth = Calendar.current.dateInterval(of: .month, for: .now)?.end
        return Timeline(entries: [LibraryEntry(date: .now, style: configuration.look.style)],
                        policy: nextMonth.map { .after($0) } ?? .never)
    }
}

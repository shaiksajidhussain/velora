#if PLAIN_WIDGETS
import SwiftUI
import WidgetKit

// The Home Screen widgets without a configuration intent, for the FlareStore build. They keep the
// standard widgets' kinds, so one already on the Home Screen carries on, and draw in the look chosen in
// the app (Settings, Home Screen widgets), which reaches them through the App Group.

private var chosenLook: WidgetStyle {
    (WidgetLook(rawValue: WidgetStore.look) ?? .cover).style
}

private struct PlainNowPlayingProvider: TimelineProvider {
    private let base = NowPlayingProvider()

    func placeholder(in context: Context) -> NowPlayingEntry { base.placeholder(in: context) }

    func getSnapshot(in context: Context, completion: @escaping (NowPlayingEntry) -> Void) {
        var entry = base.current()
        if context.isPreview, entry.snapshot == nil { entry = base.placeholder(in: context) }
        entry.style = chosenLook
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NowPlayingEntry>) -> Void) {
        var entry = base.current()
        entry.style = chosenLook
        completion(Timeline(entries: [entry], policy: .never))
    }
}

private struct PlainLibraryProvider: TimelineProvider {
    func placeholder(in context: Context) -> LibraryEntry { LibraryEntry(date: .now) }

    func getSnapshot(in context: Context, completion: @escaping (LibraryEntry) -> Void) {
        completion(LibraryEntry(date: .now, style: chosenLook))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LibraryEntry>) -> Void) {
        let nextMonth = Calendar.current.dateInterval(of: .month, for: .now)?.end
        completion(Timeline(entries: [LibraryEntry(date: .now, style: chosenLook)],
                            policy: nextMonth.map { .after($0) } ?? .never))
    }
}

struct PlainNowPlayingSquareWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: NowPlayingSquareWidget.kind, provider: PlainNowPlayingProvider()) { entry in
            CompactWidgetView(snapshot: entry.snapshot, art: entry.art, style: entry.style)
        }
        .configurationDisplayName(SharedStrings.widgetSquareLabel)
        .description(SharedStrings.widgetSquareDescription)
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct PlainNowPlayingWideWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: NowPlayingWideWidget.kind, provider: PlainNowPlayingProvider()) { entry in
            WideWidgetView(snapshot: entry.snapshot, art: entry.art, style: entry.style)
        }
        .configurationDisplayName(SharedStrings.widgetWideLabel)
        .description(SharedStrings.widgetWideDescription)
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct PlainNowPlayingPillWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: NowPlayingPillWidget.kind, provider: PlainNowPlayingProvider()) { entry in
            PillWidgetView(snapshot: entry.snapshot, art: entry.art, style: entry.style)
        }
        .configurationDisplayName(SharedStrings.widgetPillLabel)
        .description(SharedStrings.widgetPillDescription)
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct PlainLibraryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.music.bitchord.widget.library", provider: PlainLibraryProvider()) { entry in
            PlainLibraryFamily(entry: entry)
        }
        .configurationDisplayName(SharedStrings.widgetLibraryLabel)
        .description(SharedStrings.widgetLibraryDescription)
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

struct PlainPulseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.music.bitchord.widget.pulse", provider: PlainLibraryProvider()) { entry in
            PlainPulseFamily(entry: entry)
        }
        .configurationDisplayName(SharedStrings.widgetPulseLabel)
        .description(SharedStrings.widgetPulseDescription)
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

private struct PlainLibraryFamily: View {
    let entry: LibraryEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        LibraryWidgetView(style: entry.style, library: entry.library, large: family == .systemLarge)
    }
}

private struct PlainPulseFamily: View {
    let entry: LibraryEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        PulseWidgetView(style: entry.style, library: entry.library, large: family == .systemLarge, date: entry.date)
    }
}
#endif

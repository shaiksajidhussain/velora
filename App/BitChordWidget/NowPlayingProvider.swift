import WidgetKit

/// One drawing of the widget: the last snapshot the app wrote, with its cover baked.
struct NowPlayingEntry: TimelineEntry {
    var date: Date
    /// Nil when nothing has played yet.
    var snapshot: NowPlayingSnapshot?
    var art: WidgetArt?
    var style: WidgetStyle = WidgetStore.style
}

/// Reads what the app published to the App Group (MediaWidgetSnapshot.load).
///
/// The widget never asks the player: it is on screen while the app isn't running, and the snapshot
/// is what the app last said. The app reloads the timelines whenever what a widget shows changes
/// (track, play/pause, like, shuffle), so a single entry that never expires is enough.
struct NowPlayingProvider: TimelineProvider {
    func placeholder(in context: Context) -> NowPlayingEntry {
        NowPlayingEntry(date: .now, snapshot: WidgetFace.previewSnapshot, art: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (NowPlayingEntry) -> Void) {
        // The gallery shows the stand-in track until something has actually played.
        if context.isPreview, NowPlayingSnapshot.load() == nil {
            completion(placeholder(in: context))
            return
        }
        completion(current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NowPlayingEntry>) -> Void) {
        completion(Timeline(entries: [current()], policy: .never))
    }

    private func current() -> NowPlayingEntry {
        let snapshot = NowPlayingSnapshot.load()
        return NowPlayingEntry(date: .now, snapshot: snapshot, art: WidgetArt.load(for: snapshot))
    }
}

/// One drawing of the Library or Monthly Pulse widget.
struct LibraryEntry: TimelineEntry {
    var date: Date
    var library: WidgetLibrary = WidgetStore.library
    var style: WidgetStyle = WidgetStore.style
}

struct LibraryProvider: TimelineProvider {
    func placeholder(in context: Context) -> LibraryEntry { LibraryEntry(date: .now) }

    func getSnapshot(in context: Context, completion: @escaping (LibraryEntry) -> Void) {
        completion(LibraryEntry(date: .now))
    }

    /// The app reloads on a change; the one thing that changes without it is the month turning over.
    func getTimeline(in context: Context, completion: @escaping (Timeline<LibraryEntry>) -> Void) {
        let nextMonth = Calendar.current.dateInterval(of: .month, for: .now)?.end
        completion(Timeline(entries: [LibraryEntry(date: .now)], policy: nextMonth.map { .after($0) } ?? .never))
    }
}

import AppIntents
import SwiftUI
import WidgetKit

// Ports widget/MediaWidget.kt (MediaWidgetSquare, MediaWidgetWide) and widget/MediaWidgetPill.kt:
// the three entries Android's widget picker offers, in its order.

@main
struct BitChordWidgetBundle: WidgetBundle {
    var body: some Widget {
        // The standard build configures each widget with an App Intent ("Edit Widget" picks the look).
        // The FlareStore build (PLAIN_WIDGETS) draws the same five without one: WidgetKit resolves an
        // App Intent through the Shortcuts service, which refuses an app signed with FlareStore's
        // borrowed profile, so no timeline ever arrives. Their look is a setting in the app instead.
        #if PLAIN_WIDGETS
        PlainNowPlayingSquareWidget()
        PlainNowPlayingWideWidget()
        PlainNowPlayingPillWidget()
        PlainLibraryWidget()
        PlainPulseWidget()
        #else
        NowPlayingSquareWidget()
        NowPlayingWideWidget()
        NowPlayingPillWidget()
        LibraryWidget()
        PulseWidget()
        #endif
        LockToggleWidget()
        LockNowPlayingWidget()
        LockExtrasBundle().body
        if #available(iOS 18.0, *) { PlaybackControl() }
    }
}

/// "Now playing 2×2".
struct NowPlayingSquareWidget: Widget {
    static let kind = "com.music.bitchord.widget.square"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind, intent: WidgetLookIntent.self, provider: LookNowPlayingProvider()) { entry in
            CompactWidgetView(snapshot: entry.snapshot, art: entry.art, style: entry.style)
        }
        .configurationDisplayName(SharedStrings.widgetSquareLabel)
        .description(SharedStrings.widgetSquareDescription)
        .supportedFamilies([.systemSmall])
        // The band runs edge to edge over the cover, as on Android; the views pad themselves.
        .contentMarginsDisabled()
    }
}

/// "Now playing 4×2".
struct NowPlayingWideWidget: Widget {
    static let kind = "com.music.bitchord.widget.wide"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind, intent: WidgetLookIntent.self, provider: LookNowPlayingProvider()) { entry in
            WideWidgetView(snapshot: entry.snapshot, art: entry.art, style: entry.style)
        }
        .configurationDisplayName(SharedStrings.widgetWideLabel)
        .description(SharedStrings.widgetWideDescription)
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

/// "Now playing 4×1". iOS has no one-row Home Screen size; the medium slot is the closest.
struct NowPlayingPillWidget: Widget {
    static let kind = "com.music.bitchord.widget.pill"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind, intent: WidgetLookIntent.self, provider: LookNowPlayingProvider()) { entry in
            PillWidgetView(snapshot: entry.snapshot, art: entry.art, style: entry.style)
        }
        .configurationDisplayName(SharedStrings.widgetPillLabel)
        .description(SharedStrings.widgetPillDescription)
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct LibraryWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "com.music.bitchord.widget.library", intent: WidgetLookIntent.self,
                               provider: LookLibraryProvider()) { entry in
            LibraryWidgetFamily(entry: entry)
        }
        .configurationDisplayName(SharedStrings.widgetLibraryLabel)
        .description(SharedStrings.widgetLibraryDescription)
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

private struct LibraryWidgetFamily: View {
    let entry: LibraryEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        LibraryWidgetView(style: entry.style, library: entry.library, large: family == .systemLarge)
    }
}

struct PulseWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "com.music.bitchord.widget.pulse", intent: WidgetLookIntent.self,
                               provider: LookLibraryProvider()) { entry in
            PulseWidgetFamily(entry: entry)
        }
        .configurationDisplayName(SharedStrings.widgetPulseLabel)
        .description(SharedStrings.widgetPulseDescription)
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

private struct PulseWidgetFamily: View {
    let entry: LibraryEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        PulseWidgetView(style: entry.style, library: entry.library, large: family == .systemLarge, date: entry.date)
    }
}

/// The round Lock Screen button.
struct LockToggleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.music.bitchord.widget.lock.toggle", provider: NowPlayingProvider()) { entry in
            LockToggleView(snapshot: entry.snapshot)
                .containerBackground(for: .widget) {}
                .widgetURL(SharedConstants.openPlayerURL)
        }
        .configurationDisplayName(SharedStrings.widgetLockToggleLabel)
        .description(SharedStrings.widgetLockDescription)
        .supportedFamilies([.accessoryCircular])
    }
}

/// The Lock Screen strip with the song and its buttons.
struct LockNowPlayingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "com.music.bitchord.widget.lock.playing", provider: NowPlayingProvider()) { entry in
            LockNowPlayingView(snapshot: entry.snapshot)
                .containerBackground(for: .widget) {}
                .widgetURL(SharedConstants.openPlayerURL)
        }
        .configurationDisplayName("Now playing")
        .description(SharedStrings.widgetLockDescription)
        .supportedFamilies([.accessoryRectangular])
    }
}

/// Control Center (and the Lock Screen's buttons, and the Action button).
@available(iOS 18.0, *)
struct PlaybackControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.music.bitchord.control.playback") {
            ControlWidgetButton(action: TogglePlaybackIntent()) {
                Label(SharedStrings.widgetLockToggleLabel, systemImage: "playpause.fill")
            }
        }
        .displayName(LocalizedStringResource("widget_control_label", defaultValue: "VELORA play or pause"))
    }
}

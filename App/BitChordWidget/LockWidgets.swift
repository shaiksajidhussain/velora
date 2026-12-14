import SwiftUI
import WidgetKit

/// The Lock Screen extras, in a bundle of their own: one bundle's list holds ten widgets at most.
struct LockExtrasBundle: WidgetBundle {
    var body: some Widget {
        LockCatWidget()
        LockCatButtonWidget()
        LockNextWidget()
        LockLikeWidget()
    }
}

private func lockWidget<Content: View>(_ kind: String, _ name: String, _ description: String, _ family: WidgetFamily,
                                       @ViewBuilder content: @escaping (NowPlayingEntry) -> Content) -> some WidgetConfiguration {
    StaticConfiguration(kind: "com.music.bitchord.widget.lock." + kind, provider: NowPlayingProvider()) { entry in
        content(entry)
            .containerBackground(for: .widget) {}
            .widgetURL(SharedConstants.openPlayerURL)
    }
    .configurationDisplayName(name)
    .description(description)
    .supportedFamilies([family])
}

struct LockCatWidget: Widget {
    var body: some WidgetConfiguration {
        lockWidget("cat", "Cat DJ", "A cat that plays along. Tap it to change instrument.", .accessoryRectangular) {
            LockCatView(snapshot: $0.snapshot, taps: LockCat.taps)
        }
    }
}

struct LockCatButtonWidget: Widget {
    var body: some WidgetConfiguration {
        lockWidget("catbutton", "Cat button", "Tap the cat to play or pause.", .accessoryCircular) {
            LockCatButtonView(snapshot: $0.snapshot)
        }
    }
}

struct LockNextWidget: Widget {
    var body: some WidgetConfiguration {
        lockWidget("next", "Next song", "Skip to the next song.", .accessoryCircular) {
            LockActionView(action: .next, snapshot: $0.snapshot)
        }
    }
}

struct LockLikeWidget: Widget {
    var body: some WidgetConfiguration {
        lockWidget("like", "Like song", "Like the song that's playing.", .accessoryCircular) {
            LockActionView(action: .like, snapshot: $0.snapshot)
        }
    }
}

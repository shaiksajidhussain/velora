import Playback
import Foundation
import UIKit

/// Hands the Lock Screen Studio's look to the engine, which composes each cover once per look,
/// off the main thread, and caches it. Nothing renders on a timer: only a new track (the engine's
/// side) or a new look, power state or motion setting (this side) makes a new picture.
@MainActor
final class LockScreenArtwork {
    private var tracker: ChangeTracker?
    private var observers: [NSObjectProtocol] = []

    func follow(app: AppModel) {
        tracker?.cancel()
        tracker = ChangeTracker.track({ AppearanceStore.shared.lockScreen }) { [weak app] _ in
            guard let app else { return }
            Self.apply(to: app)
        }
        let names = [Notification.Name.NSProcessInfoPowerStateDidChange, UIAccessibility.reduceMotionStatusDidChangeNotification]
        observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak app] _ in
                MainActor.assumeIsolated {
                    guard let app else { return }
                    Self.apply(to: app)
                    // Animated covers follow the same power and motion rules.
                    Task { await app.currentCanvas.apply(from: app) }
                }
            }
        }
    }

    static func apply(to app: AppModel) {
        app.player.engine.nowPlayingArtworkStyle = style(for: AppearanceStore.shared.lockScreen,
                                                         lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled)
    }

    /// The engine's look for these options. Every look starts from a square, full-size cover: iOS
    /// offers its full-screen lock-screen artwork only for a large square picture, and a video's
    /// thumbnail is a 480x360 frame with black bars. Original (and every look in Low Power Mode)
    /// gets just that squaring, and only when the cover needs it: a square cover goes as it is.
    nonisolated static func style(for options: LockScreenOptions, lowPower: Bool) -> NowPlayingArtworkStyle? {
        guard options.composes(lowPower: lowPower) else {
            return NowPlayingArtworkStyle(id: "lock.square.v1") { cover in LockScreenArtworkComposer.squared(cover) }
        }
        let look = options.style
        return NowPlayingArtworkStyle(id: "lock.\(look.rawValue).v2") { cover in
            LockScreenArtworkComposer.compose(LockScreenArtworkComposer.squared(cover) ?? cover, style: look)
        }
    }

    /// Whether animated covers may go to the lock screen now.
    static var allowsAnimation: Bool {
        AppearanceStore.shared.lockScreen.allowsAnimation(lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled,
                                                          reduceMotion: UIAccessibility.isReduceMotionEnabled)
    }
}

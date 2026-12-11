#if DEBUG
import Foundation

/// DEBUG-only launch hooks for screenshots of the redesign (compiled out of Release):
///
/// - `-redesignOpenPlayer YES`: opens Now Playing over the restored queue (plays nothing).
/// - `-redesignOpen <target>`: settings, appearance, themes, homeGallery, playerGallery,
///   libraryGallery, presets, backgrounds, packs, studio, profile, album, playlist, explore, search, artist.
enum RedesignDebugLaunch {
    /// `album` / `playlist` open once per launch.
    @MainActor static var openedDetail = false
    static var target: String? { UserDefaults.standard.string(forKey: "redesignOpen") }

    /// The gallery the appearance hub should push, if any.
    static var gallery: String? {
        guard let target, ["themes", "homeGallery", "playerGallery", "libraryGallery", "presets", "backgrounds", "packs", "studio", "fonts", "lyrics", "lockScreen", "terminal"].contains(target) else { return nil }
        return target
    }

    /// Settings should push the appearance hub (directly, or on the way to a gallery).
    static var opensHub: Bool { target == "appearance" || gallery != nil }
}
#endif

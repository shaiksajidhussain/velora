import Foundation

/// Code compiled into the app, the widget extension and the Share Extension.
enum SharedConstants {
    /// App Group shared by the app and its extensions (the now-playing snapshot, the share inbox).
    static let appGroup: String = resolvedAppGroup(
        info: Bundle.main.infoDictionary ?? [:],
        profile: Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
            .flatMap { try? Data(contentsOf: $0) })

    static let declaredAppGroup = "group.com.velora.music"

    /// A sideloader re-signs the app with the tester's own Apple ID and renames the group (usually by
    /// adding their team id). Under the declared name the app and its widgets would then each write to
    /// their own private storage, so the name actually granted is read from the signature.
    static func resolvedAppGroup(info: [String: Any], profile: Data?) -> String {
        var granted = info["ALTAppGroups"] as? [String] ?? []
        // The profile is a signed wrapper around a plain property list.
        if let profile,
           let start = profile.range(of: Data("<?xml".utf8)),
           let end = profile.range(of: Data("</plist>".utf8), in: start.lowerBound..<profile.endIndex),
           let plist = try? PropertyListSerialization.propertyList(
               from: profile.subdata(in: start.lowerBound..<end.upperBound), format: nil) as? [String: Any],
           let entitlements = plist["Entitlements"] as? [String: Any] {
            granted += entitlements["com.apple.security.application-groups"] as? [String] ?? []
        }
        return granted.first { $0.hasPrefix(declaredAppGroup) } ?? granted.first ?? declaredAppGroup
    }

    /// The app's own URL scheme (`CFBundleURLSchemes` in BitChord-Info.plist).
    static let urlScheme = "bitchord"

    /// Opens the full player: the widget's tap target (Android's `PlayerDeepLink.EXTRA_OPEN_PLAYER`).
    static let openPlayerURL = URL(string: "bitchord://player")!

    /// The class the app registers under this Objective-C name to serve the widget's buttons and
    /// Siri. Looked up at run time because the widget and Share Extension are compiled from the same
    /// Shared sources but don't contain it (see ``SystemIntentBridge``).
    static let intentHandlerClassName = "BitChordSystemIntentHandler"
}

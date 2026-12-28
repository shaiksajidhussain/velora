import VeloraCore
import SwiftUI

// Ports ui/theme/Theme.kt. Android shipped SF Pro Display and hand-picked colours to look like
// Apple Music; on iOS the system font and semantic colours are that look already, so the palette
// only names the few values the app draws that iOS has no semantic colour for.

enum AppTheme {
    /// Apple Music's red, kept for the spots that want it whatever the theme (Replay's rank badge).
    static let accentRed = Color(red: 0xFA / 255, green: 0x2D / 255, blue: 0x48 / 255)

    /// The page gutter every shelf and row lines up on (Android's `PAGE_GUTTER`).
    static let gutter: CGFloat = 16
    /// Thumbnail corner shared by rows, the mini player and cards (Android's 8 dp).
    static let artCorner: CGFloat = 8
    /// The floating bars never run wider than this on an iPad or in landscape
    /// (Android's `FLOATING_BAR_MAX_WIDTH`).
    static let floatingBarMaxWidth: CGFloat = 640

    /// Tight typography in Inter, one weight lighter than the Apple Music look it began as, closer to Mochy's
    /// (Theme.kt's type scale).
    enum Typeface {
        static var display: Font { Font.inter(34, .bold, relativeTo: .largeTitle) }
        static var headlineLarge: Font { Font.inter(30, .bold, relativeTo: .largeTitle) }
        static var headline: Font { Font.inter(22, .medium, relativeTo: .title2) }
        static var titleLarge: Font { Font.inter(20, .medium, relativeTo: .title3) }
        static var title: Font { Font.inter(16, .medium, relativeTo: .body) }
        static var body: Font { Font.inter(16, .regular, relativeTo: .body) }
        static var bodySmall: Font { Font.inter(14, .regular, relativeTo: .subheadline) }
        static var label: Font { Font.inter(12, .medium, relativeTo: .caption) }
        static var labelSmall: Font { Font.inter(11, .medium, relativeTo: .caption2) }
    }
}

extension ThemeMode {
    /// The colour scheme to force on the window: nil follows the system (Android's
    /// `isSystemInDarkTheme()` under `ThemeMode.SYSTEM`).
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    /// The UIKit style the same choice maps onto, for windows SwiftUI doesn't own (the sign-in
    /// web view, share sheets).
    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: return .unspecified
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension Font {
    /// The app's own text in the interface face Font Studio has chosen. The default is Inter, the face
    /// Mochy's screens use (Modern is the system font); Roboto, Google Sans and Plus Jakarta Sans are bundled too (all SIL Open Font License, under
    /// Resources/Fonts). Any other choice is a design of the system font, which a bundled font would ignore, so those take the
    /// system font and the design applies. `relativeTo` keeps the text scaling with the reader's text size.
    static func inter(_ size: CGFloat, _ weight: Font.Weight, relativeTo style: Font.TextStyle) -> Font {
        // Views read this on the main thread; anywhere else it is the default face.
        let (family, scale): (FontFamily, CGFloat) = Thread.isMainThread
            ? MainActor.assumeIsolated { (AppearanceStore.shared.fonts.ui, AppearanceStore.shared.fonts.systemFaceScale) } : (.inter, 1)
        switch family {
        case .inter:
            let axis = FontFamily.axis(UIFont.Weight(weight))
            return .custom(FontFamily.interName(axis: axis), size: size, relativeTo: style)
        case .roboto, .googleSans, .jakarta:
            // The variable file's default instance, then the weight: SwiftUI sets it on the weight axis.
            return .custom(family.variableName ?? "", size: size, relativeTo: style).weight(weight)
        default:
            // `.system(size:)` ignores Dynamic Type, so Font Studio's text size would do nothing for these faces:
            // move the size by the same steps the interface is drawn at (against the untouched studio).
            return .system(size: size * scale, weight: weight)
        }
    }
}

extension UIFont.Weight {
    /// SwiftUI's weight as UIKit's.
    init(_ weight: Font.Weight) {
        switch weight {
        case .ultraLight: self = .ultraLight
        case .thin: self = .thin
        case .light: self = .light
        case .medium: self = .medium
        case .semibold: self = .semibold
        case .bold: self = .bold
        case .heavy: self = .heavy
        case .black: self = .black
        default: self = .regular
        }
    }
}

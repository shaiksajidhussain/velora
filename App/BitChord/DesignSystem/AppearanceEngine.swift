import SwiftUI

// The global appearance engine (Phase 3.1). There is still one source of truth, `AppearanceStore`. This
// file derives what screens draw with from the environment that `appearanceRoot` writes:
// - `AppearanceTokens`: cards, strokes, shadows, glow and corner radius.
// - `AppBackground` / `GlobalBackdrop`: the one background behind every tab. It is drawn once,
//   below the tab view, so a moving background carries on unbroken across tabs and pushed pages.

/// The background behind every tab. Theme canvas is the theme's own still colour, and the default.
/// The moving ones are generated motion: they never analyse the audio.
enum AppBackground: String, CaseIterable, Identifiable, Sendable {
    case themeCanvas, livingAurora

    var id: String { rawValue }

    var title: String {
        switch self {
        case .themeCanvas: "Theme canvas"
        case .livingAurora: "Living Aurora"
        }
    }

    var summary: String {
        switch self {
        case .themeCanvas: "Your theme's still colour."
        case .livingAurora: "Slow fields of your accent drifting behind every screen. Generated motion."
        }
    }

    /// Whether the background replaces the pages' own canvas (the pages turn clear over it).
    var isGlobal: Bool { self != .themeCanvas }
}

/// What a themed surface is drawn with, derived from the theme and the glass setting.
struct AppearanceTokens {
    let accent: Color
    let cardFill: Color
    let cardStroke: Color
    let shadow: Color
    let glow: Color
    let corner: CGFloat
    /// How much of the accent tints glass, 0…1.
    let glassTint: Double

    init(theme: AppearanceTheme, glass: GlassIntensity) {
        accent = theme.accentColor
        let fill: Double = switch glass {
        case .reduced: 1
        case .standard: 0.82
        case .rich: 0.62
        }
        cardFill = theme.elevatedColor.opacity(fill)
        cardStroke = (theme.isDark ? Color.white : Color.black).opacity(glass == .rich ? 0.12 : 0.07)
        shadow = .black.opacity(theme.isDark ? 0.35 : 0.1)
        glow = theme.accentColor.opacity(glass == .reduced ? 0.15 : 0.32)
        corner = Space.cardCorner
        glassTint = switch glass {
        case .reduced: 0
        case .standard: 0.08
        case .rich: 0.16
        }
    }
}

extension EnvironmentValues {
    /// Tokens for the current theme and glass setting. Computed, so nothing can fall out of step.
    var appearanceTokens: AppearanceTokens { AppearanceTokens(theme: appearanceTheme, glass: glassIntensity) }

    /// Whether a global background is showing behind the window's pages, so their canvas turns
    /// clear. Set only at the window root: sheets keep their own canvas.
    @Entry var globalBackgroundActive: Bool = false
}

/// A card in the theme's surface colours: elevated fill, hairline stroke and soft shadow.
private struct ThemedCard<S: InsettableShape>: ViewModifier {
    let shape: S
    var glow = false
    @Environment(\.appearanceTokens) private var tokens

    func body(content: Content) -> some View {
        content
            .background(shape.fill(tokens.cardFill))
            .overlay(shape.strokeBorder(tokens.cardStroke, lineWidth: 0.5))
            .shadow(color: glow ? tokens.glow : tokens.shadow, radius: glow ? 18 : 10, y: glow ? 0 : 4)
    }
}

extension View {
    func themedCard(in shape: some InsettableShape = RoundedRectangle(cornerRadius: Space.cardCorner, style: .continuous), glow: Bool = false) -> some View {
        modifier(ThemedCard(shape: shape, glow: glow))
    }
}

/// The background behind every tab, drawn behind each tab's navigation stack. Pausing, Reduce Motion and Low
/// Power are handled by the motion views themselves.
struct GlobalBackdrop: View {
    let background: AppBackground
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            theme.id == .system ? Color(uiColor: .systemBackground) : theme.canvasColor
            switch background {
            case .themeCanvas:
                EmptyView()
            case .livingAurora:
                LivingAurora(colors: [theme.accentColor, RGB(hex: 0x7C3AED).color, RGB(hex: 0x0EA5E9).color],
                             base: .clear, energy: 0.55)
                    .opacity(colorScheme == .dark ? 0.55 : 0.3)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Whether Low Power Mode is on, kept current: moving backgrounds hold a still frame while it is.
@Observable
final class PowerState {
    static let shared = PowerState()
    private(set) var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @ObservationIgnored private var observer: NSObjectProtocol?

    private init() {
        observer = NotificationCenter.default.addObserver(forName: Notification.Name.NSProcessInfoPowerStateDidChange,
                                                          object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { PowerState.shared.lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled }
        }
    }
}

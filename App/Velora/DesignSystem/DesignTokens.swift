import SwiftUI

// Spacing, motion, type and glass tokens for the redesign (adapted from the VELORA design system).
// The existing `AppTheme` tokens stay valid; these sit beside them.

enum Space {
    static let xs: CGFloat = 4, s: CGFloat = 8, m: CGFloat = 12, l: CGFloat = 16, xl: CGFloat = 24, xxl: CGFloat = 32
    /// Page inset: the same gutter every shelf lines up on.
    static let inset: CGFloat = AppTheme.gutter + 4
    static let cardCorner: CGFloat = 18
    static let heroCorner: CGFloat = 28
}

/// One motion language for the whole app. The numbers follow what Mochy's Compose source uses most:
/// a fast-out-slow-in curve (cubic 0.4, 0, 0.2, 1) over 160-320 ms for fades and moves, and springs with
/// damping 0.7-0.9 at a stiffness near 420-520 (about a 0.28-0.31 s response) for anything that follows a finger.
/// Reach for these instead of writing a one-off curve, so every screen settles the same way.
enum Motion {
    /// Material's standard curve, the one most of Mochy's fades and moves ride on.
    static func standard(_ duration: Double) -> Animation { .timingCurve(0.4, 0, 0.2, 1, duration: duration) }
    /// Tiny state changes: press feedback, icon swaps, a toggle.
    static let quick = standard(0.16)
    /// Fades and small moves.
    static let fade = standard(0.2)
    /// Most content changes: a row appearing, a bar fading, a label swapping.
    static let ease = standard(0.26)
    /// Larger moves: panels, sheets' inner content, a header changing.
    static let emphasized = standard(0.32)
    /// Full-screen scale changes.
    static let slow = standard(0.42)
    /// Settles a gesture-driven change: damping 0.8, stiffness about 420.
    static let settle = Animation.spring(response: 0.31, dampingFraction: 0.8)
    /// A touch livelier for things that are pressed or flicked: damping 0.7, stiffness 500.
    static let lively = Animation.spring(response: 0.28, dampingFraction: 0.72)

    static let expand = Animation.spring(duration: 0.55, bounce: 0.12)
    static let snappy = Animation.spring(duration: 0.32, bounce: 0.18)
    static let palette = Animation.easeInOut(duration: 0.9)
    static let gentle = Animation.easeInOut(duration: 0.35)

    /// The animation to use under the current motion budget: none when motion is off.
    static func scaled(_ animation: Animation, _ intensity: MotionIntensity) -> Animation? {
        intensity == .off ? nil : animation
    }
}

/// Scales fixed editorial sizes with Dynamic Type. Large display sizes grow more gently so
/// headlines stay on screen at accessibility sizes.
enum TypeScale {
    static func factor(_ size: DynamicTypeSize) -> CGFloat {
        switch size {
        case .xSmall: 0.82
        case .small: 0.88
        case .medium: 0.94
        case .large: 1
        case .xLarge: 1.12
        case .xxLarge: 1.24
        case .xxxLarge: 1.35
        case .accessibility1: 1.6
        case .accessibility2: 1.9
        case .accessibility3: 2.2
        case .accessibility4: 2.5
        case .accessibility5: 2.8
        @unknown default: 1
        }
    }

    static func scaled(_ base: CGFloat, for size: DynamicTypeSize) -> CGFloat {
        let damping: CGFloat = base >= 40 ? 0.35 : base >= 26 ? 0.6 : 1
        return (base * (1 + (factor(size) - 1) * damping)).rounded()
    }
}

private struct ScaledFont: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize
    let size: CGFloat
    let weight: Font.Weight
    let design: Font.Design
    func body(content: Content) -> some View {
        let font = Font.system(size: TypeScale.scaled(size, for: typeSize), weight: weight, design: design == .default ? nil : design)
        // The default design is left to Font Studio's interface face; a chosen one (the editorial
        // serif) is set again on the text, because the interface face would otherwise replace it.
        if design == .default { content.font(font) } else { content.font(font).fontDesign(design) }
    }
}

private struct EyebrowFont: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize
    var size: CGFloat
    func body(content: Content) -> some View {
        content.font(.system(size: TypeScale.scaled(size, for: typeSize), weight: .semibold).width(.expanded)).fontWidth(.expanded)
    }
}

private struct FlexibleLineLimit: ViewModifier {
    @Environment(\.dynamicTypeSize) private var typeSize
    let lines: Int
    func body(content: Content) -> some View { content.lineLimit(typeSize > .large ? nil : lines) }
}

/// Liquid Glass on iOS 26, a material elsewhere or when the user asks for Reduced glass.
private struct GlassSurface<S: Shape>: ViewModifier {
    @Environment(\.glassIntensity) private var intensity
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let tint: Color?
    let interactive: Bool
    let shape: S

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), intensity != .reduced, !reduceTransparency {
            var glass: Glass = intensity == .rich ? .clear : .regular
            if let tint { glass = glass.tint(tint) }
            if interactive { glass = glass.interactive() }
            return AnyView(content.glassEffect(glass, in: shape))
        }
        return AnyView(content.background(reduceTransparency ? AnyShapeStyle(.background) : AnyShapeStyle(.regularMaterial), in: shape))
    }
}

extension View {
    /// Editorial serif (New York) that follows Dynamic Type.
    func displayFont(_ size: CGFloat, weight: Font.Weight = .regular) -> some View {
        modifier(ScaledFont(size: size, weight: weight, design: .serif))
    }

    /// System type at a designed size that follows Dynamic Type.
    func scaledFont(_ size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(ScaledFont(size: size, weight: weight, design: design))
    }

    /// Tracked, expanded small label that follows Dynamic Type.
    func eyebrowFont(_ size: CGFloat = 11) -> some View { modifier(EyebrowFont(size: size)) }

    /// A line limit that applies at default text sizes only; larger sizes wrap.
    func flexibleLineLimit(_ lines: Int) -> some View { modifier(FlexibleLineLimit(lines: lines)) }

    /// Liquid Glass following the Glass Intensity setting and Reduce Transparency.
    func glassSurface(in shape: some Shape = Capsule(), tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(GlassSurface(tint: tint, interactive: interactive, shape: shape))
    }
}

/// Small tracked uppercase label above a heading.
struct Eyebrow: View {
    let text: String
    var color: Color = .secondary

    init(_ text: String, color: Color = .secondary) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text.uppercased()).eyebrowFont().tracking(1.2).foregroundStyle(color)
    }
}

/// Honesty marker for generated motion and labelled content.
struct SourceBadge: View {
    let label: String
    var dot: Color = .accentColor

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(dot).frame(width: 5, height: 5)
            Text(label.uppercased()).eyebrowFont(9.5).tracking(1.1)
        }
        .foregroundStyle(.primary.opacity(0.85))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .glassSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

/// Circular glass button with a 44 pt minimum target.
struct GlassIconButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.38, weight: .semibold))
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassSurface(in: Circle(), interactive: true)
        .accessibilityLabel(label)
    }
}

/// The theme's canvas behind a page or sheet, so every screen, list and sheet shares it. System
/// leaves the system backgrounds alone; a page that paints itself (artwork washes, Home and
/// Library layouts) draws over this.
private struct ThemedCanvas: ViewModifier {
    @Environment(\.appearanceTheme) private var theme
    @Environment(\.globalBackgroundActive) private var global

    /// One structure whatever the theme: switching branches here changed the page's identity and
    /// rebuilt the navigation stack under a theme change. Over a global background the page is clear.
    func body(content: Content) -> some View {
        let system = theme.id == .system
        content
            .scrollContentBackground(system && !global ? .automatic : .hidden)
            .background {
                ZStack {
                    (global ? Color.clear : system ? Color(uiColor: .systemBackground) : theme.canvasColor)
                    // A custom theme's fill: still, drawn once.
                    if !global, let studio = theme.studio { studio.fillView }
                }
                .ignoresSafeArea()
            }
            .modifier(ClearNavigationContainer(active: global))
    }
}

/// Clears the navigation stack's own opaque container so the global background below the tab view
/// shows through (iOS 18+). Applied only while a global background is on: a page-drawn container
/// background otherwise sways the glass bars' style (see HomeStyleBackdrop).
private struct ClearNavigationContainer: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        if active, #available(iOS 18.0, *) {
            content.containerBackground(Color.clear, for: .navigation)
        } else {
            content
        }
    }
}

extension View {
    func themedCanvas() -> some View { modifier(ThemedCanvas()) }
}

/// Pins a colour scheme on a subtree, navigation bar included; nil pins nothing. Used for a layout's
/// designed scheme when the person has turned on Layout colours.
struct LayoutScheme: ViewModifier {
    let scheme: ColorScheme?

    func body(content: Content) -> some View {
        if let scheme {
            content
                .environment(\.colorScheme, scheme)
                .toolbarColorScheme(scheme, for: .navigationBar)
        } else {
            content
        }
    }
}

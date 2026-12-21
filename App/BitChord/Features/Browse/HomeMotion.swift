import SwiftUI

// Reel's arrival animation: its sections blur, rise and fade in the first time they are drawn.
// The other Home layouts keep to their normal motion (the soft blur at the screen edge while
// they scroll). Holds still with Reduce Motion, Low Power Mode or a hot device.

extension View {
    /// A Reel section's first appearance: rises, fades and un-blurs once per launch, never while scrolling back.
    @ViewBuilder
    func homeReveal(_ key: String, on: Bool = true, covers: Bool = false) -> some View {
        if on { modifier(ReelAppear(key: key, covers: covers)) } else { self }
    }
}

extension View {
    /// A card gives under the finger: shrinks a little while it is held and springs back.
    func homeCardPress(_ pressed: Bool) -> some View { modifier(HomeCardPress(pressed: pressed)) }
}

private struct HomeCardPress: ViewModifier {
    let pressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let held = pressed && !reduceMotion
        content
            .scaleEffect(held ? 0.96 : 1)
            .opacity(held ? 0.88 : 1)
            .animation(Motion.lively, value: held)
    }
}

extension View {
    /// Cards ease as a row scrolls sideways: the ones at the edges are a little smaller, softer and
    /// blurred, and sharpen as they slide in. Driven by the scroll itself, like the system's own
    /// carousels; never an offset, so a neighbour can't be overlapped. Inside a row that doesn't
    /// scroll sideways it does nothing.
    func homeCardScroll(_ on: Bool = true) -> some View { modifier(HomeCardScroll(on: on)) }
}

extension EnvironmentValues {
    /// Off on screens that scroll without these animations (Radio).
    @Entry var homeScrollAnimates = true
}

private struct HomeCardScroll: ViewModifier {
    var on = true
    @Environment(\.homeScrollAnimates) private var animates
    @AppStorage(HomeAnimKeys.enabled) private var enabled = true
    @AppStorage(HomeAnimKeys.horizontal) private var styleRaw = HorizontalScrollStyle.fadeScale.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ViewBuilder
    func body(content: Content) -> some View {
        let s = HorizontalScrollStyle(rawValue: styleRaw) ?? .fadeScale
        if on && animates && enabled && !reduceMotion && !PowerState.shared.reduced && s != .none {
            content.scrollTransition(.interactive, axis: .horizontal) { view, phase in
                s.look(min(max(phase.value, -1), 1), phase.isIdentity).apply(view)
            }
        } else {
            content
        }
    }
}


// MARK: - Temporary: scroll animation styles

/// One look of a card or section while it scrolls: every style is a choice of these numbers.
struct ScrollLook {
    func apply(_ v: EmptyVisualEffect) -> some VisualEffect {
        v.opacity(opacity).scaleEffect(scale)
            .rotation3DEffect(.degrees(rotateX), axis: (1, 0, 0), perspective: 0.6)
            .rotation3DEffect(.degrees(rotateY), axis: (0, 1, 0), perspective: 0.5)
            .rotationEffect(.degrees(rotateZ))
            .blur(radius: blur).offset(x: dx, y: dy)
    }

    var opacity = 1.0, scale = 1.0, rotateX = 0.0, rotateY = 0.0, rotateZ = 0.0, blur = 0.0
    var dx = 0.0, dy = 0.0
}

enum HomeAnimKeys {
    /// The Appearance switch for all the scroll animations on Home.
    static let enabled = "home.anim.enabled"
    static let vertical = "home.anim.vertical"
    static let horizontal = "home.anim.horizontal"
}

/// How a Home section comes in as the page scrolls up and down.
enum VerticalScrollStyle: String, CaseIterable, Identifiable {
    case none, mixed, fadeUp, fade, fadeDown, slideLeft, slideRight, zoomIn, zoomOut, flipUp, flipSide, blurIn, spring, slowRise
    case scrollFade, scrollScale, scrollTilt, scrollSlide
    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: "None"
        case .mixed: "Mixed: zoom for covers, fade up for lists"
        case .fadeUp: "Fade up"
        case .fade: "Fade"
        case .fadeDown: "Fade down"
        case .slideLeft: "Slide from left"
        case .slideRight: "Slide from right"
        case .zoomIn: "Zoom in"
        case .zoomOut: "Zoom out"
        case .flipUp: "Flip up"
        case .flipSide: "Flip sideways"
        case .blurIn: "Blur in"
        case .spring: "Spring pop"
        case .slowRise: "Slow rise"
        case .scrollFade: "Follow scroll: fade"
        case .scrollScale: "Follow scroll: scale"
        case .scrollTilt: "Follow scroll: tilt"
        case .scrollSlide: "Follow scroll: slide"
        }
    }

    var isScrollDriven: Bool { [.scrollFade, .scrollScale, .scrollTilt, .scrollSlide].contains(self) }
    var dx: CGFloat { self == .slideLeft ? -70 : self == .slideRight ? 70 : 0 }
    var dy: CGFloat {
        switch self {
        case .fadeUp: 36
        case .fadeDown: -36
        case .blurIn: 20
        case .spring: 60
        case .slowRise: 70
        default: 0
        }
    }
    var scale: CGFloat {
        switch self {
        case .fadeUp: 0.97
        case .zoomIn: 0.85
        case .zoomOut: 1.12
        case .spring: 0.9
        default: 1
        }
    }
    var rotateX: Double { self == .flipUp ? -70 : 0 }
    var rotateY: Double { self == .flipSide ? 60 : 0 }
    var blur: CGFloat { self == .blurIn ? 14 : 0 }
    var animation: Animation {
        switch self {
        case .fade: .easeOut(duration: 0.7)
        case .spring: .spring(response: 0.55, dampingFraction: 0.55)
        case .slowRise: .easeOut(duration: 1.3)
        case .flipUp, .flipSide: .easeOut(duration: 0.8)
        default: .spring(response: 0.6, dampingFraction: 0.88)
        }
    }

    /// The scroll-following looks: `value` runs -1 (leaving the top) … 0 (in place) … 1 (entering from the bottom).
    func look(_ value: Double, _ identity: Bool) -> ScrollLook {
        var l = ScrollLook()
        switch self {
        case .scrollFade: l.opacity = identity ? 1 : 0.25; l.dy = value * 30
        case .scrollScale: l.scale = identity ? 1 : 0.9; l.opacity = identity ? 1 : 0.6
        case .scrollTilt: l.rotateX = -35 * value; l.opacity = identity ? 1 : 0.6
        default: l.dx = abs(value) * 60; l.opacity = identity ? 1 : 0.5
        }
        return l
    }
}

/// How a card in a sideways row eases as it nears an edge.
enum HorizontalScrollStyle: String, CaseIterable, Identifiable {
    case none, fadeScale, fade, scaleDown, tilt, fan, parallax, lift, blur, coverflow, flip
    var id: String { rawValue }

    var title: String {
        switch self {
        case .none: "None"
        case .fadeScale: "Fade + shrink"
        case .fade: "Fade"
        case .scaleDown: "Shrink"
        case .tilt: "3D tilt"
        case .fan: "Fan"
        case .parallax: "Parallax"
        case .lift: "Lift"
        case .blur: "Soft blur"
        case .coverflow: "Cover flow"
        case .flip: "Flip"
        }
    }

    func look(_ value: Double, _ identity: Bool) -> ScrollLook {
        let edge = abs(value)
        var l = ScrollLook()
        switch self {
        case .fade: l.opacity = 1 - 0.7 * edge
        case .scaleDown: l.scale = 1 - 0.15 * edge
        case .tilt: l.rotateY = -35 * value; l.opacity = 1 - 0.2 * edge
        case .fan: l.rotateZ = 8 * value; l.dy = 16 * edge
        case .parallax: l.dx = -value * 28; l.opacity = 1 - 0.3 * edge
        case .lift: l.scale = 1 - 0.1 * edge; l.dy = 18 * edge
        case .blur: l.blur = 3 * edge; l.opacity = 1 - 0.4 * edge; l.scale = 1 - 0.08 * edge
        case .coverflow: l.rotateY = -55 * value; l.scale = 1 - 0.15 * edge
        case .flip: l.rotateY = 80 * value; l.opacity = 1 - 0.5 * edge
        default: l.opacity = 1 - 0.4 * edge; l.scale = 1 - 0.08 * edge
        }
        return l
    }
}

/// Temporary: a button on Home that picks how sections and rows animate while scrolling.
struct HomeAnimPicker: View {
    @AppStorage(HomeAnimKeys.vertical) private var vertical = VerticalScrollStyle.fadeUp.rawValue
    @AppStorage(HomeAnimKeys.horizontal) private var horizontal = HorizontalScrollStyle.fadeScale.rawValue

    var body: some View {
        Menu {
            Picker("Scrolling up and down", selection: $vertical) {
                ForEach(VerticalScrollStyle.allCases) { Text($0.title).tag($0.rawValue) }
            }
            Picker("Scrolling sideways", selection: $horizontal) {
                ForEach(HorizontalScrollStyle.allCases) { Text($0.title).tag($0.rawValue) }
            }
        } label: {
            Label("Animations", systemImage: "wand.and.stars")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Capsule().fill(.black.opacity(0.6)))
                .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 0.5))
        }
    }
}

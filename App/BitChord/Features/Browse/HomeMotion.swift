import SwiftUI

// Reel's arrival animation: its sections blur, rise and fade in the first time they are drawn.
// The other Home layouts keep to their normal motion (the soft blur at the screen edge while
// they scroll). Holds still with Reduce Motion, Low Power Mode or a hot device.

extension View {
    /// A Reel section's first appearance: rises, fades and un-blurs once per launch, never while scrolling back.
    @ViewBuilder
    func homeReveal(_ key: String, on: Bool = true) -> some View {
        if on { modifier(ReelAppear(key: key)) } else { self }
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
    /// Sections ease in and out as they scroll through the screen edges, driven by the scroll itself
    /// like the system's own lists: a little less opaque and a little smaller at the edge, never moved,
    /// so a neighbour can't be overlapped.
    func homeScrollSoft(on: Bool = true) -> some View { modifier(HomeScrollSoft(on: on)) }
}

private struct HomeScrollSoft: ViewModifier {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ViewBuilder
    func body(content: Content) -> some View {
        if on && !reduceMotion && !PowerState.shared.reduced {
            content.scrollTransition(.interactive, axis: .vertical) { view, phase in
                // Motion blur at the screen edges: strongest as a section leaves or arrives, gone once
                // it is in the clear. Never an offset, so a neighbour can't be overlapped.
                view
                    .opacity(phase.isIdentity ? 1 : 0.45)
                    .scaleEffect(phase.isIdentity ? 1 : 0.95)
                    .blur(radius: min(abs(phase.value), 1) * 7)
            }
        } else {
            content
        }
    }
}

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
    /// Cards ease as a row scrolls sideways: the ones at the edges are a little smaller, softer and
    /// blurred, and sharpen as they slide in. Driven by the scroll itself, like the system's own
    /// carousels; never an offset, so a neighbour can't be overlapped. Inside a row that doesn't
    /// scroll sideways it does nothing.
    func homeCardScroll(_ on: Bool = true) -> some View { modifier(HomeCardScroll(on: on)) }
}

private struct HomeCardScroll: ViewModifier {
    var on = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ViewBuilder
    func body(content: Content) -> some View {
        if on && !reduceMotion && !PowerState.shared.reduced {
            content.scrollTransition(.interactive, axis: .horizontal) { view, phase in
                view
                    .opacity(phase.isIdentity ? 1 : 0.6)
                    .scaleEffect(phase.isIdentity ? 1 : 0.92)
                    .blur(radius: min(abs(phase.value), 1) * 3)
            }
        } else {
            content
        }
    }
}

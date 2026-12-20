import SwiftUI

// Home motion shared by every layout, after Mochy's Home: sections blur and rise in the first
// time they are drawn, a card gives under the finger while it is held, and the lead section
// drifts, softens and fades as it scrolls away. The layouts draw only their own content; the
// motion lives here and in `cardGestures`, so a new layout gets all of it for free.
// Everything holds still with Reduce Motion, Low Power Mode or a hot device.

extension View {
    /// A section's first appearance: rises, fades and un-blurs once per launch, never while scrolling back.
    @ViewBuilder
    func homeReveal(_ key: String, on: Bool = true) -> some View {
        if on { modifier(ReelAppear(key: key)) } else { self }
    }

    /// The lead section of the feed leaves softly: at a fifth of the scroll, blurring and fading.
    func homeScrollAway() -> some View { modifier(HomeScrollAway()) }

    /// A card gives under the finger: shrinks a little while it is held and springs back.
    func homeCardPress(_ pressed: Bool) -> some View { modifier(HomeCardPress(pressed: pressed)) }
}

private struct HomeScrollAway: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion || PowerState.shared.reduced {
            content
        } else {
            content.visualEffect { view, proxy in
                let away = max(-proxy.frame(in: .scrollView).minY, 0)
                return view
                    .offset(y: away * 0.2)
                    .blur(radius: min(away / 40, 10))
                    .opacity(1 - min(away / 1200, 0.45))
            }
        }
    }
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

/// Applies `homeScrollAway` only for the layouts that don't have a lead of their own (Reel's hero already leaves).
struct HeroLeavesSoftly: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on { content.homeScrollAway() } else { content }
    }
}

import SwiftUI

// Soft, depth-of-field motion shared across the app: things blur and fade at the edge of the
// screen while they scroll, blur in when a page or tab arrives, and blur out when pressed. Every
// effect holds still with Reduce Motion, Low Power Mode or a hot device.

private struct EdgeBlur: ViewModifier {
    let axis: Axis
    let radius: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if reduceMotion || PowerState.shared.reduced {
            content
        } else {
            content.scrollTransition(axis: axis) { view, phase in
                view
                    .blur(radius: phase.isIdentity ? 0 : radius)
                    .opacity(phase.isIdentity ? 1 : 0.55)
                    .scaleEffect(phase.isIdentity ? 1 : 0.97)
            }
        }
    }
}

/// Blurs when the page arrives (a pushed screen, a presented sheet): from soft and slightly low to
/// sharp, once each time it appears.
private struct ArrivalBlur: ViewModifier {
    let radius: CGFloat
    let rise: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settled = false

    func body(content: Content) -> some View {
        let done = settled || reduceMotion || PowerState.shared.reduced
        content
            .blur(radius: done ? 0 : radius)
            .opacity(done ? 1 : 0.3)
            .scaleEffect(done ? 1 : 1.04)
            .offset(y: done ? 0 : rise)
            .onAppear {
                guard !done else { return }
                withAnimation(Motion.emphasized) { settled = true }
            }
            .onDisappear { settled = false }
    }
}

/// A button style that softens the label while it is held and sharpens as it is released.
struct BlurPressStyle: ButtonStyle {
    var radius: CGFloat = 5
    var scale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .blur(radius: configuration.isPressed ? radius : 0)
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(Motion.ease, value: configuration.isPressed)
    }
}

extension View {
    /// Rows in a vertical scroll view blur and fade as they leave the top and bottom edge.
    func rowEdgeBlur(radius: CGFloat = 5) -> some View { modifier(EdgeBlur(axis: .vertical, radius: radius)) }

    /// Cards in a sideways scroll view blur and fade as they leave the left and right edge.
    func cardEdgeBlur(radius: CGFloat = 6) -> some View { modifier(EdgeBlur(axis: .horizontal, radius: radius)) }

    /// Blurs the page in each time it appears.
    func arrivalBlur(radius: CGFloat = 24, rise: CGFloat = 8) -> some View {
        modifier(ArrivalBlur(radius: radius, rise: rise))
    }
}

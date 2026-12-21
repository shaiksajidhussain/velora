import SwiftUI

/// A tab comes in softly every time it is switched to, the first visit included. The old blur-in
/// keyed off "selected" flipping, so a tab first built already selected never flipped and arrived
/// with no motion; only the second visit animated.
struct TabArrival: ViewModifier {
    let selected: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = false

    private var calm: Bool { reduceMotion || PowerState.shared.reduced }

    func body(content: Content) -> some View {
        content
            .blur(radius: arrived || calm ? 0 : 10)
            .opacity(arrived || calm ? 1 : 0.15)
            .scaleEffect(arrived || calm ? 1 : 1.04)
            .onChange(of: selected, initial: true) { _, now in
                if now {
                    // A frame later, so the soft state is drawn before it eases away.
                    DispatchQueue.main.async {
                        withAnimation(.spring(response: 0.46, dampingFraction: 0.88)) { arrived = true }
                    }
                } else {
                    // Out of sight: reset without a trace, so the next arrival plays again.
                    var instant = Transaction(animation: nil)
                    instant.disablesAnimations = true
                    withTransaction(instant) { arrived = false }
                }
            }
    }
}

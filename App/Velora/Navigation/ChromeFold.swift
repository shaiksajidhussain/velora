import SwiftUI

/// What a scroll tells the bottom chrome. As a page scrolls down the tab bar and the mini player
/// above it shrink a touch together, reading one shared value so they move on the same frames, and
/// they come back as soon as the page scrolls up or reaches the top. The value is drawn straight from
/// the finger (no animation while dragging), then released with the app's settle spring.
@MainActor @Observable
final class ChromeFold {
    static let shared = ChromeFold()

    /// 0 at rest to 1 fully squeezed.
    private(set) var squeeze: CGFloat = 0
    /// How much smaller the chrome gets at full squeeze.
    static let amount: CGFloat = 0.05
    private let threshold: CGFloat = 150
    private var travelled: CGFloat = 0

    func scrolled(by delta: CGFloat, atTop: Bool) {
        // A jump (a page change, a scroll-to-top) is not a finger.
        guard abs(delta) < 400 else { return }
        if atTop { release(); return }
        if delta > 0.5 {
            travelled = min(travelled + delta, threshold)
            squeeze = travelled / threshold
        } else if delta < -0.5 {
            travelled = max(travelled + delta * 2.2, 0)
            squeeze = travelled / threshold
        }
    }

    func release() {
        travelled = 0
        guard squeeze != 0 else { return }
        withAnimation(Motion.settle) { squeeze = 0 }
    }
}

/// Shrinks its content toward the screen's bottom edge by the shared squeeze.
struct ChromeSqueeze: ViewModifier {
    private let fold = ChromeFold.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let scale = reduceMotion ? 1 : 1 - ChromeFold.amount * fold.squeeze
        content.scaleEffect(scale, anchor: .bottom)
    }
}

extension View {
    /// The bottom chrome (tab bar, mini player) follows the page's scroll together.
    func chromeSqueeze() -> some View { modifier(ChromeSqueeze()) }

    /// Reports this scroll view's travel to the bottom chrome.
    @ViewBuilder
    func feedsChromeFold() -> some View {
        if #available(iOS 18, *) {
            onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y + $0.contentInsets.top }) { old, new in
                ChromeFold.shared.scrolled(by: new - old, atTop: new <= 1)
            }
        } else {
            self
        }
    }
}

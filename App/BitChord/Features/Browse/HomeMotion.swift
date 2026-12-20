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

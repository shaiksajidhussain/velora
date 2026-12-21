import CoreGraphics

/// The maths of swiping to change song, shared by the mini player and the full player: how far the
/// change has got, where the finger's travel gives way at the queue's ends, and whether a release
/// commits. The views draw the old song leaving and the next one arriving from these.
enum SongSwipe {
    /// 0 at rest, 1 once the old song has fully left.
    static func progress(_ travel: CGFloat, span: CGFloat) -> CGFloat {
        min(abs(travel) / max(span, 1), 1)
    }

    /// The finger's travel, held back to a quarter where there is no song to go to: the row gives a
    /// little, then resists.
    static func travel(_ translation: CGFloat, hasNeighbour: Bool) -> CGFloat {
        hasNeighbour ? translation : translation * 0.25
    }

    /// Whether letting go changes the song: far enough, or flicked the same way fast enough.
    static func commits(translation: CGFloat, predictedEnd: CGFloat, threshold: CGFloat) -> Bool {
        if abs(translation) >= threshold { return true }
        return abs(predictedEnd) >= threshold * 2.5 && (predictedEnd < 0) == (translation < 0) && translation != 0
    }

    /// Which way the song is going: dragging left brings the next one in (right to left reversed).
    static func isForward(_ translation: CGFloat, rightToLeft: Bool = false) -> Bool {
        rightToLeft ? translation > 0 : translation < 0
    }
}

import Foundation

/// Where AVFoundation will look before it plays a YouTube stream, so those bytes can be fetched
/// all at once.
///
/// YouTube's AAC is fragmented MP4, one fragment per ten seconds or so, and before the first
/// sample AVFoundation visits every fragment's `moof`, one after another: a round trip each, some
/// thirty for a five-minute song, which put a tapped song ten seconds from sound on a slow link.
/// The `sidx` box near the top of the file says where every fragment starts, so the loader fetches
/// all those openings together, then tells AVFoundation any range is there on demand: it then reads
/// just the boxes it needs, off the disk.
enum FragmentStartPrimer {
    /// How far past a fragment's start is fetched: its `moof` (under 2 KB for ten seconds of AAC)
    /// and the `mdat` header after it.
    static let reach: Int64 = 4 * 1_024
    /// Longer than this (an hours-long upload) and the requests would cost more than they save.
    static let maxFragments = 400

    enum Index: Equatable {
        /// The `sidx` ends past the bytes in hand: read this many from the start and ask again.
        case needs(Int)
        /// The ranges to fetch, in file order.
        case windows([Range<Int64>])
    }

    /// Reads `head`, the file's opening, of a resource `length` bytes long. Nil when there is no
    /// `sidx` to go by.
    static func index(_ head: Data, length: Int64) -> Index? {
        let bytes = [UInt8](head)
        func number(_ at: Int, _ count: Int) -> UInt64 {
            bytes[at..<at + count].reduce(0) { $0 << 8 | UInt64($1) }
        }
        var box = 0
        while box + 8 <= bytes.count {
            let size = Int(number(box, 4))
            let type = String(decoding: bytes[box + 4..<box + 8], as: UTF8.self)
            if type == "moof" || type == "mdat" || size < 8 { return nil }
            guard type == "sidx" else {
                box += size
                continue
            }
            let end = box + size
            guard end <= bytes.count else { return .needs(end) }
            guard size >= 32 else { return nil }
            // version/flags, reference id, timescale; then earliest time and first offset, 4 or 8
            // bytes each by version; then two reserved bytes and the count.
            let width = bytes[box + 8] == 0 ? 4 : 8
            var at = box + 20 + width
            guard at + width + 4 <= end else { return nil }
            let firstOffset = number(at, width)
            at += width + 2
            let count = Int(number(at, 2))
            at += 2
            guard count > 1, count <= maxFragments, at + count * 12 <= end, firstOffset < UInt64(max(length, 0)) else { return nil }
            var start = Int64(end) + Int64(firstOffset)
            var windows: [Range<Int64>] = []
            for _ in 0..<count {
                let reference = number(at, 4)
                // The top bit marks a reference to another index rather than to media.
                guard reference & 0x8000_0000 == 0, start < length else { return nil }
                windows.append(start..<min(length, start + reach))
                start += Int64(reference)
                at += 12
            }
            return .windows(windows)
        }
        return nil
    }
}

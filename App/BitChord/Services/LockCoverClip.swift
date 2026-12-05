import AVFoundation
import CoreImage
import CryptoKit
import Foundation
import Playback

/// A tall (3:4) looping clip made from a track's still cover, for the iPhone's full-screen lock
/// screen. iOS 26 draws the lock screen full screen only from animated artwork under the public
/// `MPNowPlayingInfoProperty3x4AnimatedArtwork` key; a still cover, however large, stays small.
/// Tracks with a Canvas tall clip use that instead; this is the stand-in for every other track.
///
/// The clip is the cover over a blurred, darkened copy of itself, with a slow zoom that ends
/// where it began so the loop has no seam. Rendered once per cover, off the main thread, and
/// kept in Caches; a short H.264 file of a few hundred KB.
enum LockCoverClip {
    static let pixels = CGSize(width: 720, height: 960)
    static let fps: Int32 = 30
    static let seconds = 4
    /// How far the zoom goes at its peak: small, so it reads as life rather than motion.
    static let zoom: CGFloat = 0.04
    /// Bumped whenever the picture changes, so the system drops what it holds under the old id.
    static let version = "v4"
    static let cacheLimit = 30

    static var directory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LockCoverClips", isDirectory: true)
    }

    /// The clip for the cover at `coverURL`: from the cache, or fetched and rendered now. Nil when
    /// the cover can't be read or the file can't be written; the still cover then stands.
    static func clip(for coverURL: URL, session: URLSession, itemID: String?) async -> NowPlayingAnimatedArtwork? {
        let name = Self.name(for: coverURL)
        let file = directory.appendingPathComponent(name + ".mp4")
        let artwork = NowPlayingAnimatedArtwork(fileURL: file, pixels: pixels, artworkID: "cover/\(name)", itemID: itemID)
        if FileManager.default.fileExists(atPath: file.path) { return artwork }
        let data: Data?
        if coverURL.isFileURL { data = try? Data(contentsOf: coverURL) } else { data = try? await session.data(from: coverURL).0 }
        guard !Task.isCancelled, let data, let cover = NowPlayingArtworkLoaderImage.decode(data) else { return nil }
        let written = await Task.detached(priority: .utility) { () -> Bool in
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return render(cover, to: file)
        }.value
        guard written else { return nil }
        prune(keeping: file)
        return artwork
    }

    /// A stable file name for a cover and this version of the picture.
    static func name(for coverURL: URL) -> String {
        let digest = SHA256.hash(data: Data((version + "|" + coverURL.absoluteString).utf8))
        return digest.prefix(12).map { String(format: "%02x", $0) }.joined()
    }

    /// The zoom at frame `index` of `count`: 1 at both ends, 1 + ``zoom`` halfway, eased.
    static func scale(frame index: Int, of count: Int) -> CGFloat {
        let phase = CGFloat(index) / CGFloat(max(count, 1))
        return 1 + zoom * (1 - cos(2 * .pi * phase)) / 2
    }

    /// How much wider than the clip the cover is drawn: a little, so the art fills the lock
    /// screen's width edge to edge from the top, as Apple's own tall covers do, losing only a thin
    /// margin (5% a side) that covers keep clear anyway.
    static let overscan: CGFloat = 800.0 / 720.0

    /// The cover's place in the clip (Core Graphics coordinates, origin at the bottom): across the
    /// full width and against the top. iOS shows the clip's whole width, from under the status bar
    /// down to the controls, with the clock over the art; the blur fills the rest below.
    static var coverRect: CGRect {
        let side = (pixels.width * overscan).rounded()
        return CGRect(x: ((pixels.width - side) / 2).rounded(), y: pixels.height - side, width: side, height: side)
    }

    // MARK: Rendering

    /// Writes the clip to `file`. False on any failure, with nothing left behind.
    static func render(_ cover: CGImage, to file: URL) -> Bool {
        let square = LockScreenArtworkComposer.squared(cover) ?? cover
        guard let base = backdrop(for: square) else { return false }
        // Its own partial file: the next track's prefetch and the track itself may render the same
        // cover at once, and the first to finish wins.
        let partial = file.deletingLastPathComponent().appendingPathComponent(UUID().uuidString + ".part")
        defer { try? FileManager.default.removeItem(at: partial) }
        guard encode(base: base, cover: square, to: partial) else { return false }
        if (try? FileManager.default.moveItem(at: partial, to: file)) != nil { return true }
        return FileManager.default.fileExists(atPath: file.path)
    }

    /// The frame behind the cover: the cover filling 3:4, blurred and darkened.
    static func backdrop(for cover: CGImage) -> CGImage? {
        let size = pixels
        let input = CIImage(cgImage: cover)
        let fill = max(size.width / input.extent.width, size.height / input.extent.height)
        let scaled = input.transformed(by: CGAffineTransform(scaleX: fill, y: fill))
        let centred = scaled.transformed(by: CGAffineTransform(
            translationX: (size.width - scaled.extent.width) / 2, y: (size.height - scaled.extent.height) / 2))
        let blurred = centred.clampedToExtent()
            .applyingGaussianBlur(sigma: 40)
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.9])
            .cropped(to: CGRect(origin: .zero, size: size))
        return CIContext(options: [.cacheIntermediates: false]).createCGImage(blurred, from: CGRect(origin: .zero, size: size))
    }

    private static func encode(base: CGImage, cover: CGImage, to file: URL) -> Bool {
        let width = Int(pixels.width), height = Int(pixels.height)
        guard let writer = try? AVAssetWriter(outputURL: file, fileType: .mp4) else { return false }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 2_000_000, AVVideoMaxKeyFrameIntervalKey: Int(fps)],
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
        ])
        guard writer.canAdd(input) else { return false }
        writer.add(input)
        guard writer.startWriting() else { return false }
        writer.startSession(atSourceTime: .zero)

        let count = Int(fps) * seconds
        let coverRect = Self.coverRect
        let fade = Self.fadeMask(height: Int(coverRect.height))
        for index in 0..<count {
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
            guard let pool = adaptor.pixelBufferPool else { break }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
            guard let buffer else { break }
            CVPixelBufferLockBaseAddress(buffer, [])
            if let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height,
                                   bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                                   space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                   bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) {
                ctx.interpolationQuality = .high
                let s = scale(frame: index, of: count)
                ctx.translateBy(x: pixels.width / 2, y: pixels.height / 2)
                ctx.scaleBy(x: s, y: s)
                ctx.translateBy(x: -pixels.width / 2, y: -pixels.height / 2)
                ctx.draw(base, in: CGRect(origin: .zero, size: pixels))
                // Darkened, so the clock and controls read on it and the cover stands forward.
                ctx.setFillColor(CGColor(gray: 0, alpha: 0.4))
                ctx.fill(CGRect(origin: .zero, size: pixels))
                // The cover's foot fades into the blur, as Apple's tall covers fade into the controls.
                ctx.saveGState()
                if let fade { ctx.clip(to: coverRect, mask: fade) }
                ctx.draw(cover, in: coverRect)
                ctx.restoreGState()
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            if !adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(index), timescale: fps)) { break }
        }
        input.markAsFinished()
        // The last frame holds for its full 1/30 s, so the loop is exactly `seconds` long.
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(count), timescale: fps))
        let done = DispatchSemaphore(value: 0)
        writer.finishWriting { done.signal() }
        done.wait()
        return writer.status == .completed
    }

    /// A one-pixel-wide mask down the cover: opaque, then easing to clear over its lowest 12%.
    static func fadeMask(height: Int) -> CGImage? {
        guard height > 0 else { return nil }
        let start = Double(height) * 0.88
        var rows = [UInt8](repeating: 255, count: height)
        for y in 0..<height where Double(y) > start {
            let t = (Double(y) - start) / (Double(height) - start)
            rows[y] = UInt8((255 * (1 - t * t * (3 - 2 * t))).rounded())
        }
        guard let provider = CGDataProvider(data: Data(rows) as CFData) else { return nil }
        // Row 0 is the top. A mask's white shows what is drawn through it.
        return CGImage(width: 1, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: 1,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    /// Keeps the newest ``cacheLimit`` clips.
    private static func prune(keeping file: URL) {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
        let dated = files.filter { $0.pathExtension == "mp4" && $0 != file }.map {
            ($0, (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast)
        }.sorted { $0.1 > $1.1 }
        for (old, _) in dated.dropFirst(cacheLimit - 1) { try? fm.removeItem(at: old) }
    }
}

/// Decodes cover bytes (the same rule the engine's loader uses).
enum NowPlayingArtworkLoaderImage {
    static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}

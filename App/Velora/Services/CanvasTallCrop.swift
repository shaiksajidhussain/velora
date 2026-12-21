import AVFoundation
import CoreGraphics
import Foundation

/// The iPhone lock screen takes an animated cover only in 1:1 or 3:4. A 9:16 Canvas (720x1280)
/// fits neither, so a centred 3:4 slice of it is made once, on the phone, and kept beside the
/// other clips. The original file is left as it is.
enum CanvasTallCrop {
    /// Whether a clip of this shape is a 9:16-ish portrait that a centred 3:4 slice suits.
    static func isTallerThan3x4(_ size: CGSize) -> Bool {
        guard size.width > 0, size.height > 0 else { return false }
        let aspect = size.width / size.height
        return aspect >= 0.4 && aspect < 0.68
    }

    /// A centred 3:4 copy of `clip`, or nil when it can't be made.
    static func tallCopy(of clip: URL) async -> URL? {
        let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CanvasTall", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let out = folder.appendingPathComponent(clip.deletingPathExtension().lastPathComponent + ".3x4.mp4")
        if FileManager.default.fileExists(atPath: out.path) { return out }

        let asset = AVURLAsset(url: clip)
        guard let track = try? await asset.loadTracks(withMediaType: .video).first,
              let natural = try? await track.load(.naturalSize),
              let transform = try? await track.load(.preferredTransform),
              let duration = try? await asset.load(.duration), duration.seconds > 0 else { return nil }
        let upright = natural.applying(transform)
        let width = Int(abs(upright.width)), height = Int(abs(upright.height))
        // Even sizes, as the encoder wants.
        let targetWidth = width - width % 2
        let targetHeight = (targetWidth * 4 / 3) - (targetWidth * 4 / 3) % 2
        guard targetWidth > 0, targetHeight > 0, targetHeight <= height else { return nil }
        let fps = (try? await track.load(.nominalFrameRate)).map { $0 > 0 ? $0 : 30 } ?? 30

        let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
        layer.setTransform(transform.concatenating(CGAffineTransform(translationX: 0, y: -CGFloat(height - targetHeight) / 2)), at: .zero)
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: duration)
        instruction.layerInstructions = [layer]
        let composition = AVMutableVideoComposition()
        composition.renderSize = CGSize(width: targetWidth, height: targetHeight)
        composition.frameDuration = CMTime(value: 1, timescale: CMTimeScale(max(1, fps.rounded())))
        composition.instructions = [instruction]

        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else { return nil }
        session.videoComposition = composition
        let partial = out.appendingPathExtension("part")
        try? FileManager.default.removeItem(at: partial)
        do {
            try await session.export(to: partial, as: .mp4)
            try FileManager.default.moveItem(at: partial, to: out)
            return out
        } catch {
            try? FileManager.default.removeItem(at: partial)
            return nil
        }
    }
}

import AVFoundation
import XCTest
@testable import BitChord

final class CanvasTallCropTests: XCTestCase {
    func testAShapeIsTallerThan3x4OnlyForPortraitsLikeA9x16Canvas() {
        XCTAssertTrue(CanvasTallCrop.isTallerThan3x4(CGSize(width: 720, height: 1280)))
        XCTAssertFalse(CanvasTallCrop.isTallerThan3x4(CGSize(width: 720, height: 960)))
        XCTAssertFalse(CanvasTallCrop.isTallerThan3x4(CGSize(width: 1000, height: 1000)))
        XCTAssertFalse(CanvasTallCrop.isTallerThan3x4(.zero))
    }

    func testA9x16ClipBecomesA3x4OneThatStillDecodes() async throws {
        let source = try await Self.makeClip(width: 72, height: 128)
        let made = await CanvasTallCrop.tallCopy(of: source)
        let copy = try XCTUnwrap(made, "the slice is made")
        let tracks = try await AVURLAsset(url: copy).loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let size = try await track.load(.naturalSize)
        XCTAssertEqual(size.width, 72)
        XCTAssertEqual(size.height, 96)
        XCTAssertEqual(size.width / size.height, 0.75, accuracy: 0.001)
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: copy))
        let frame = try await generator.image(at: .zero).image
        XCTAssertEqual(frame.width, 72)
    }

    /// A short solid-colour clip of the given size.
    private static func makeClip(width: Int, height: Int) async throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("tall-crop-\(UUID().uuidString).mp4")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        for frame in 0..<30 {
            while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 2_000_000) }
            var buffer: CVPixelBuffer?
            CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, nil, &buffer)
            let pixels = try XCTUnwrap(buffer)
            CVPixelBufferLockBaseAddress(pixels, [])
            memset(CVPixelBufferGetBaseAddress(pixels), 0x80, CVPixelBufferGetDataSize(pixels))
            CVPixelBufferUnlockBaseAddress(pixels, [])
            adaptor.append(pixels, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 15))
        }
        input.markAsFinished()
        await writer.finishWriting()
        XCTAssertEqual(writer.status, .completed)
        return url
    }
}

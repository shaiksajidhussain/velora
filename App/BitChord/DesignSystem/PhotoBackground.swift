import ImageIO
import SwiftUI
import UIKit

/// The listener's own photo as the app's background. A copy, sized for a screen, is kept in the
/// app's own storage, so it stays when the original is deleted from the library.
@MainActor @Observable
final class PhotoBackground {
    static let shared = PhotoBackground()

    private(set) var image: UIImage?
    /// 0 (sharp) … 1 (frosted).
    var blur: Double {
        didSet { defaults.set(blur, forKey: Self.blurKey) }
    }

    static let blurKey = "appearance.photoBackgroundBlur"
    /// Enough for the largest iPhone, behind blur or a dimming layer.
    static let maxPixels = 1_800

    @ObservationIgnored private let file: URL
    @ObservationIgnored private let defaults: UserDefaults

    init(directory: URL = URL.applicationSupportDirectory.appending(path: "Backgrounds", directoryHint: .isDirectory),
         defaults: UserDefaults = .standard) {
        self.file = directory.appending(path: "photo.jpg")
        self.defaults = defaults
        self.blur = defaults.object(forKey: Self.blurKey) as? Double ?? 0.4
        self.image = UIImage(contentsOfFile: file.path(percentEncoded: false))
    }

    /// Keeps `data` as the background photo. False when it isn't a picture or can't be saved.
    @discardableResult
    func use(_ data: Data) -> Bool {
        // Thumbnailed by ImageIO: a 48-megapixel photo is never decoded whole, and it comes out
        // the right way up.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Self.maxPixels,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let small = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let jpeg = UIImage(cgImage: small).jpegData(compressionQuality: 0.85) else { return false }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try jpeg.write(to: file, options: .atomic)
        } catch {
            return false
        }
        image = UIImage(data: jpeg)
        return true
    }
}

/// The photo, blurred as chosen and dimmed enough for white text. Drawn once, like every background.
struct PhotoBackdrop: View {
    private var photo: PhotoBackground { .shared }

    var body: some View {
        if let image = photo.image {
            GeometryReader { proxy in
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .blur(radius: photo.blur * proxy.size.width * 0.1, opaque: true)
                    .clipped()
                    .overlay(LinearGradient(colors: [.black.opacity(0.45), .black.opacity(0.3), .black.opacity(0.55)],
                                            startPoint: .top, endPoint: .bottom))
                    .drawingGroup()
            }
        } else {
            ZStack {
                LinearGradient(colors: [Color(white: 0.22), Color(white: 0.08)], startPoint: .top, endPoint: .bottom)
                Image(systemName: "photo.badge.plus")
                    .font(.largeTitle)
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
    }
}

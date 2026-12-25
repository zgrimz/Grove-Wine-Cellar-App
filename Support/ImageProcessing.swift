import UIKit

/// Turns a picked photo into what the app keeps and uploads.
enum ImageProcessing {
    /// Long edge, in pixels, of a stored label photo. Label text stays legible at this size, it is
    /// within what both AI providers accept without resizing the image again themselves, and a
    /// photo comes to a few hundred kilobytes, which keeps the store and iCloud small.
    static let fullLongEdge: CGFloat = 1568
    static let fullQuality: CGFloat = 0.7

    /// Long edge of the thumbnail a list row draws.
    static let thumbnailLongEdge: CGFloat = 240
    static let thumbnailQuality: CGFloat = 0.6

    /// A photo as the app stores it. `full` is also exactly what a label scan uploads, so a photo
    /// is encoded once.
    struct Processed: Equatable {
        let full: Data
        let thumbnail: Data
    }

    /// Resize and compress a picked photo. Nil if it can't be encoded.
    static func process(_ image: UIImage) -> Processed? {
        guard let full = jpeg(from: image, longEdge: fullLongEdge, quality: fullQuality),
              let thumbnail = jpeg(from: image, longEdge: thumbnailLongEdge, quality: thumbnailQuality)
        else { return nil }
        return Processed(full: full, thumbnail: thumbnail)
    }

    /// `image` as a JPEG whose long edge is at most `longEdge` pixels, keeping its aspect ratio
    /// and its orientation.
    static func jpeg(from image: UIImage, longEdge: CGFloat, quality: CGFloat) -> Data? {
        let size = fittedSize(for: image.size, scale: image.scale, longEdge: longEdge)
        guard size.width >= 1, size.height >= 1 else { return nil }

        // Scale 1, so `size` is in pixels. The default format renders at the screen's scale, which
        // would make the result two or three times larger on each edge than asked for.
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: quality)
    }

    /// The pixel size to render: the image's own size, shrunk to fit `longEdge`. Never enlarged.
    static func fittedSize(for pointSize: CGSize, scale: CGFloat, longEdge: CGFloat) -> CGSize {
        let pixels = CGSize(width: pointSize.width * scale, height: pointSize.height * scale)
        let longest = max(pixels.width, pixels.height)
        guard longest > longEdge else {
            return CGSize(width: pixels.width.rounded(), height: pixels.height.rounded())
        }
        let ratio = longEdge / longest
        return CGSize(width: (pixels.width * ratio).rounded(), height: (pixels.height * ratio).rounded())
    }
}

/// Decoded list-row thumbnails, keyed by the owning photo's stable uuid.
///
/// `UIImage(data:)` inside a row's `body` re-parses the JPEG on every body evaluation, so a scroll
/// through the cellar repeats the same decodes over and over. A photo is never edited in place
/// (replacing one creates a new ``WinePhoto`` with a new uuid), so a uuid-keyed cache is safe.
/// `NSCache` empties itself under memory pressure.
enum ThumbnailCache {
    private static let cache: NSCache<NSUUID, UIImage> = {
        let cache = NSCache<NSUUID, UIImage>()
        cache.countLimit = 300
        return cache
    }()

    /// The decoded thumbnail for `uuid`, decoding `data` on a miss. Nil for undecodable bytes.
    static func thumbnail(uuid: UUID, data: Data) -> UIImage? {
        if let hit = cache.object(forKey: uuid as NSUUID) { return hit }
        guard let image = UIImage(data: data) else { return nil }
        cache.setObject(image, forKey: uuid as NSUUID)
        return image
    }
}

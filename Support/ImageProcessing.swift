import UIKit

/// Prepares a photo for upload to an AI provider.
enum ImageProcessing {
    /// Long edge, in pixels, of an uploaded label photo. Label text stays legible at this size, and
    /// it is within what both providers accept without resizing the image again themselves.
    static let uploadLongEdge: CGFloat = 1568
    static let uploadQuality: CGFloat = 0.7

    /// `image` as a JPEG whose long edge is at most `uploadLongEdge` pixels, keeping its aspect ratio.
    static func uploadJPEG(from image: UIImage) -> Data? {
        let size = uploadSize(for: image.size, scale: image.scale)
        guard size.width >= 1, size.height >= 1 else { return nil }

        // Scale 1, so `size` is in pixels. The default format renders at the screen's scale, which
        // would make the upload two or three times larger on each edge than asked for.
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: uploadQuality)
    }

    /// The pixel size to upload: the image's own size, shrunk to fit `uploadLongEdge`. Never enlarged.
    static func uploadSize(for pointSize: CGSize, scale: CGFloat) -> CGSize {
        let pixels = CGSize(width: pointSize.width * scale, height: pointSize.height * scale)
        let longEdge = max(pixels.width, pixels.height)
        guard longEdge > uploadLongEdge else {
            return CGSize(width: pixels.width.rounded(), height: pixels.height.rounded())
        }
        let ratio = uploadLongEdge / longEdge
        return CGSize(width: (pixels.width * ratio).rounded(), height: (pixels.height * ratio).rounded())
    }
}

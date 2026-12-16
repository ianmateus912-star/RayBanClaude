import UIKit

/// Photos for Claude are downscaled before sending: image tokens grow with the pixel count, and
/// 768 px on the long edge (about 600 tokens instead of about 1,500) is still enough for signs,
/// labels and dashboard lights. The full-size photo stays on the phone (e.g. for "save the photo").
enum PhotoSize {
    static let maxEdge: CGFloat = 768
    private static let jpegQuality: CGFloat = 0.8

    /// Downscaled JPEG; the original if it is already small or cannot be decoded
    static func forClaude(_ jpeg: Data) -> Data {
        guard let image = UIImage(data: jpeg) else { return jpeg }
        let longEdge = max(image.size.width, image.size.height)
        guard longEdge > maxEdge else { return jpeg }
        let scale = maxEdge / longEdge
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: jpegQuality) ?? jpeg
    }
}

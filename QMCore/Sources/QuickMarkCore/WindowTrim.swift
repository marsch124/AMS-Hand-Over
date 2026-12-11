import CoreGraphics
import Foundation

/// 0.32: a window picture can come back larger than the window itself (the Mac fits the window into the size asked for),
/// leaving see-through space below or beside it. Beautify painted that space white. These rules cut it away.
public enum WindowTrim {
    /// The smallest pixel rectangle (top-left origin) holding every pixel that is not see-through.
    /// `alpha` is one byte per pixel, row by row from the top. Nil when the whole picture is see-through.
    public static func contentBounds(alpha: [UInt8], width: Int, height: Int, threshold: UInt8 = 8) -> CGRect? {
        guard width > 0, height > 0, alpha.count >= width * height else { return nil }
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            let row = y * width
            for x in 0..<width where alpha[row + x] > threshold {
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if y < minY { minY = y }
                if y > maxY { maxY = y }
            }
        }
        guard maxX >= 0 else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    /// The screen rectangle (Mac points, origin bottom left) that matches the kept part of the picture.
    public static func trimmedRect(_ rect: CGRect, imageWidth: Int, imageHeight: Int, kept: CGRect) -> CGRect {
        guard imageWidth > 0, imageHeight > 0 else { return rect }
        let sx = rect.width / CGFloat(imageWidth), sy = rect.height / CGFloat(imageHeight)
        let w = kept.width * sx, h = kept.height * sy
        return CGRect(x: rect.minX + kept.minX * sx, y: rect.maxY - kept.minY * sy - h, width: w, height: h)
    }
}

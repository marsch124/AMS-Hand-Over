#if canImport(UIKit)
import UIKit
import ImageIO

/// A picture that is a PNG exactly as big as this phone's screen is, in practice, a screenshot.
enum ScreenshotGuess {
    static func looksLikeScreenshot(_ url: URL) -> Bool {
        guard url.pathExtension.lowercased() == "png",
              let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int, let h = props[kCGImagePropertyPixelHeight] as? Int else { return false }
        let b = UIScreen.main.nativeBounds
        let sw = Int(b.width), sh = Int(b.height)
        return (w == sw && h == sh) || (w == sh && h == sw)
    }
}
#endif

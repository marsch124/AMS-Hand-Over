import Foundation
import CoreGraphics

/// 0.21 rules for capture: a taken key, a QR code that may be opened, a frame moved with Space.
public enum CaptureRules {
    /// The words under a capture key that another app already holds.
    public static func takenKeyNote(keyName: String) -> String {
        "Another app uses \(keyName) already. This key does nothing until you change it here or in the other app."
    }

    /// The line at the top of the menu bar menu while at least one capture key is taken (nil when none).
    public static let takenKeyMenuLine = "A capture key is taken by another app \u{2014} open Keys\u{2026}"

    /// A web link that may be opened: http or https only, and it must have a host. Anything else is shown as words only.
    public static func openableLink(_ content: String) -> URL? {
        let s = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, !s.contains(where: { $0.isWhitespace }),
              let url = URL(string: s), let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    /// The frame moved by `delta` while Space is held; its size stays and it stays inside `bounds` (its own screen).
    public static func movedFrame(_ frame: CGRect, by delta: CGSize, within bounds: CGRect) -> CGRect {
        var r = frame.offsetBy(dx: delta.width, dy: delta.height)
        r.origin.x = min(max(r.origin.x, bounds.minX), max(bounds.minX, bounds.maxX - r.width))
        r.origin.y = min(max(r.origin.y, bounds.minY), max(bounds.minY, bounds.maxY - r.height))
        return r
    }

    /// The pixels of a frozen screen picture under `rect` (Mac screen coordinates, origin bottom left).
    /// `screenFrame` is that screen's frame; the picture is the whole screen, top left first.
    /// nil when the area is empty or not on this screen; an area over the edge is trimmed to the screen.
    public static func pixelRect(of rect: CGRect, inScreen screenFrame: CGRect, imageWidth: Int, imageHeight: Int) -> CGRect? {
        guard screenFrame.width > 0, screenFrame.height > 0, imageWidth > 0, imageHeight > 0 else { return nil }
        let r = rect.intersection(screenFrame)
        guard !r.isNull, r.width >= 1, r.height >= 1 else { return nil }
        let sx = CGFloat(imageWidth) / screenFrame.width, sy = CGFloat(imageHeight) / screenFrame.height
        let px = CGRect(x: (r.minX - screenFrame.minX) * sx, y: (screenFrame.maxY - r.maxY) * sy, width: r.width * sx, height: r.height * sy)
        return px.integral.intersection(CGRect(x: 0, y: 0, width: imageWidth, height: imageHeight))
    }
}

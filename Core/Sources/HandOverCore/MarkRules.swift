import Foundation
import CoreGraphics

// Rules of the iPhone and iPad Mark screen that hold without a screen (0.51).

/// Rule: each tool remembers its own colour and its own thickness between pictures.
/// A number that was never saved, or one outside what the tool offers, gives the tool's own start value.
public enum MarkMemory {
    public static func colourKey(_ tool: String) -> String { "mark.colour." + tool }
    public static func sizeKey(_ tool: String) -> String { "mark.size." + tool }

    public static func value(_ key: String, fallback: Int, range: ClosedRange<Int>, in defaults: UserDefaults) -> Int {
        guard let n = defaults.object(forKey: key) as? Int, range.contains(n) else { return fallback }
        return n
    }
}

/// Rule: the crop frame works like the one in Photos. A corner or an edge is dragged; the frame never leaves the
/// picture and never gets smaller than `minSize`; dragging inside moves the whole frame. All in 0...1 of the picture.
public enum CropRule {
    public static let whole = CGRect(x: 0, y: 0, width: 1, height: 1)

    /// The sides a finger has taken hold of; none = the whole frame moves.
    public struct Grip: Equatable, Sendable {
        public var left = false, right = false, top = false, bottom = false
        public var isMove: Bool { !(left || right || top || bottom) }
        public init(left: Bool = false, right: Bool = false, top: Bool = false, bottom: Bool = false) {
            self.left = left; self.right = right; self.top = top; self.bottom = bottom
        }
    }

    /// What a touch at `p` takes hold of (screen points); nil = further than `reach` outside the frame.
    public static func grip(at p: CGPoint, frame r: CGRect, reach: CGFloat) -> Grip? {
        guard r.insetBy(dx: -reach, dy: -reach).contains(p) else { return nil }
        var g = Grip()
        // Inside the frame a side reaches in at most a quarter of the frame, so the middle of even a small
        // frame is left for moving it; outside the frame the full reach holds.
        let inX = min(reach, r.width / 4), inY = min(reach, r.height / 4)
        if p.x <= r.minX + inX { g.left = true } else if p.x >= r.maxX - inX { g.right = true }
        if p.y <= r.minY + inY { g.top = true } else if p.y >= r.maxY - inY { g.bottom = true }
        return g
    }

    private static func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { max(lo, min(max(lo, hi), v)) }

    /// The frame after the held sides moved by `d`.
    public static func resized(_ base: CGRect, grip g: Grip, by d: CGPoint, minSize m: CGSize) -> CGRect {
        var x0 = base.minX, x1 = base.maxX, y0 = base.minY, y1 = base.maxY
        // Never asks a frame to grow: a frame that is already smaller than the least size keeps its size as the least.
        let mw = min(m.width, 1, base.width), mh = min(m.height, 1, base.height)
        if g.left { x0 = clamp(x0 + d.x, 0, x1 - mw) }
        if g.right { x1 = clamp(x1 + d.x, min(1, x0 + mw), 1) }
        if g.top { y0 = clamp(y0 + d.y, 0, y1 - mh) }
        if g.bottom { y1 = clamp(y1 + d.y, min(1, y0 + mh), 1) }
        return CGRect(x: x0, y: y0, width: max(0, x1 - x0), height: max(0, y1 - y0))
    }

    /// The whole frame moved by `d`, kept inside the picture.
    public static func moved(_ base: CGRect, by d: CGPoint) -> CGRect {
        let w = min(1, base.width), h = min(1, base.height)
        return CGRect(x: clamp(base.minX + d.x, 0, 1 - w), y: clamp(base.minY + d.y, 0, 1 - h), width: w, height: h)
    }

    /// A frame that keeps (nearly) all of the picture is no crop.
    public static func isWhole(_ r: CGRect) -> Bool {
        r.minX < 0.003 && r.minY < 0.003 && r.maxX > 0.997 && r.maxY > 0.997
    }
}

/// Rule (0.53): a finger that rests at the end of a new arrow for half a second makes the arrow straight.
public enum HoldRule {
    public static let seconds: Double = 0.5
    /// How far the finger may tremble while it rests, in points.
    public static let slack: CGFloat = 6
    /// Shorter than this is not an arrow yet.
    public static let leastLength: CGFloat = 24
    /// A finger that moves on this far after resting draws a curved arrow again (a pause while aiming is no wish).
    public static let letGo: CGFloat = 20
    public static func moved(from rest: CGPoint, to p: CGPoint) -> Bool { hypot(p.x - rest.x, p.y - rest.y) > slack }
    public static func movedOn(from rest: CGPoint, to p: CGPoint) -> Bool { hypot(p.x - rest.x, p.y - rest.y) > letGo }
    public static func longEnough(_ a: CGPoint, _ b: CGPoint) -> Bool { hypot(b.x - a.x, b.y - a.y) >= leastLength }
}

/// Rule (0.52): a note travels with the picture as a band of words under it, never on it. The words are sized
/// by the picture's width so they read like the screen's own text; a narrow picture gets a band at least 480 wide.
public enum NoteBandRule {
    public static let maxLength = 2000
    public static let leastWidth: CGFloat = 480
    public static func canvasWidth(pictureWidth w: CGFloat) -> CGFloat { max(w, leastWidth) }
    public static func fontSize(width: CGFloat) -> CGFloat { min(96, max(20, (width * 0.036).rounded())) }
    public static func pad(fontSize: CGFloat) -> CGFloat { (fontSize * 0.8).rounded() }
    public static let maxLines = 60
    /// The note as it is kept: no spaces or empty lines at either end, at most `maxLength` letters, never more than
    /// one empty line in a row, and at most `maxLines` lines (what comes after is joined onto the last line, so no
    /// word is lost and the band cannot grow without end).
    public static func clean(_ s: String) -> String {
        // Every kind of line end becomes one plain line end first, so pasted text keeps its lines as they were.
        let plain = s.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let cut = String(plain.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxLength))
        var lines: [String] = []
        for raw in cut.components(separatedBy: "\n") {
            if raw.trimmingCharacters(in: .whitespaces).isEmpty {
                if let last = lines.last, !last.isEmpty { lines.append("") }
            } else { lines.append(raw) }
        }
        while lines.last == "" { lines.removeLast() }
        if lines.count > maxLines {
            let rest = lines[(maxLines - 1)...].filter { !$0.isEmpty }.joined(separator: " ")
            lines = Array(lines[..<(maxLines - 1)]) + [rest]
        }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Rule: dragging a corner of a text makes it smoothly bigger or smaller, by how far the finger is from the
/// opposite corner compared with where it began. The size is a share of the picture's width.
public enum TextScaleRule {
    public static let smallest: CGFloat = 0.012
    public static let largest: CGFloat = 0.30

    public static func scaled(_ factor: CGFloat, from start: CGFloat, to now: CGFloat) -> CGFloat {
        guard start > 1 else { return factor }
        return min(largest, max(smallest, factor * now / start))
    }
}

import Foundation

/// The eight handles round the crop frame.
public enum CropHandle: CaseIterable {
    case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left
}

/// The crop rectangle in points from the top left of the picture (y grows downwards).
public enum CropRule {
    public static let minimumSize = 16.0

    /// Two corners (any direction) turned into a rectangle held inside `bounds`; nil when smaller than the minimum.
    public static func rect(from a: MarkPoint, to b: MarkPoint, bounds: (width: Double, height: Double)) -> (x: Double, y: Double, width: Double, height: Double)? {
        let x0 = max(0, min(min(a.x, b.x), bounds.width)), x1 = max(0, min(max(a.x, b.x), bounds.width))
        let y0 = max(0, min(min(a.y, b.y), bounds.height)), y1 = max(0, min(max(a.y, b.y), bounds.height))
        guard x1 - x0 >= minimumSize, y1 - y0 >= minimumSize else { return nil }
        return (x0, y0, x1 - x0, y1 - y0)
    }

    /// Dragging one handle to `p`: the opposite sides stay where they are; the result stays inside `bounds`
    /// and never gets smaller than the minimum.
    public static func drag(_ handle: CropHandle, current r: (x: Double, y: Double, width: Double, height: Double), to p: MarkPoint,
                            bounds: (width: Double, height: Double)) -> (x: Double, y: Double, width: Double, height: Double) {
        var l = r.x, t = r.y, rt = r.x + r.width, b = r.y + r.height
        let px = max(0, min(p.x, bounds.width)), py = max(0, min(p.y, bounds.height))
        switch handle {
        case .topLeft: l = px; t = py
        case .top: t = py
        case .topRight: rt = px; t = py
        case .right: rt = px
        case .bottomRight: rt = px; b = py
        case .bottom: b = py
        case .bottomLeft: l = px; b = py
        case .left: l = px
        }
        l = min(l, rt - minimumSize); t = min(t, b - minimumSize)
        rt = max(rt, l + minimumSize); b = max(b, t + minimumSize)
        return (l, t, rt - l, b - t)
    }

    /// The crop in pixels of the picture: points × (pixel width / point width), rounded, kept inside the picture.
    public static func pixelRect(_ r: (x: Double, y: Double, width: Double, height: Double),
                                 pointSize: (width: Double, height: Double), pixelSize: (width: Int, height: Int))
        -> (x: Int, y: Int, width: Int, height: Int) {
        let sx = Double(pixelSize.width) / pointSize.width, sy = Double(pixelSize.height) / pointSize.height
        let x = max(0, min(Int((r.x * sx).rounded()), pixelSize.width - 1))
        let y = max(0, min(Int((r.y * sy).rounded()), pixelSize.height - 1))
        let w = max(1, min(Int((r.width * sx).rounded()), pixelSize.width - x))
        let h = max(1, min(Int((r.height * sy).rounded()), pixelSize.height - y))
        return (x, y, w, h)
    }
}

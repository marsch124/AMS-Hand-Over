import Foundation

/// A point, kept free of AppKit so the rules can be tested in seconds.
public struct MarkPoint: Equatable {
    public var x: Double
    public var y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
}

/// The three marks and how their shapes are worked out.
public enum Geometry {
    /// Shift while drawing: `b` turned round `a` to the nearest `stepDegrees` (5 since 0.23; was 45), same length.
    public static func snapped(from a: MarkPoint, to b: MarkPoint, stepDegrees: Double = 5) -> MarkPoint {
        let dx = b.x - a.x, dy = b.y - a.y
        let len = (dx * dx + dy * dy).squareRoot()
        guard len > 0 else { return b }
        let step = stepDegrees * .pi / 180
        let ang = (atan2(dy, dx) / step).rounded() * step
        return MarkPoint(a.x + cos(ang) * len, a.y + sin(ang) * len)
    }

    /// The two end points of an arrow head (the "wings") at the tip `to`, for a line that starts at `from`.
    /// The head length grows a little with the stroke width and never passes 40 % of the line.
    /// A line shorter than 2 points has no head (returns nil).
    public static func arrowHead(from: MarkPoint, to: MarkPoint, strokeWidth: Double) -> (MarkPoint, MarkPoint)? {
        let dx = to.x - from.x, dy = to.y - from.y
        let length = (dx * dx + dy * dy).squareRoot()
        guard length >= 2 else { return nil }
        let head = min(max(strokeWidth * 4.0, 12), length * 0.4)
        let angle = atan2(dy, dx)
        let spread = Double.pi / 7   // about 25.7 degrees each side
        let a = MarkPoint(to.x - head * cos(angle - spread), to.y - head * sin(angle - spread))
        let b = MarkPoint(to.x - head * cos(angle + spread), to.y - head * sin(angle + spread))
        return (a, b)
    }

    /// The box between two corners, whichever way the mouse was dragged: (x, y, width, height), width and height never negative.
    public static func box(from: MarkPoint, to: MarkPoint) -> (x: Double, y: Double, width: Double, height: Double) {
        (min(from.x, to.x), min(from.y, to.y), abs(to.x - from.x), abs(to.y - from.y))
    }

    /// A drag shorter than this many points (in both directions) is a mis-click and draws nothing.
    public static let minimumDrag = 4.0

    public static func isRealDrag(from: MarkPoint, to: MarkPoint) -> Bool {
        abs(to.x - from.x) >= minimumDrag || abs(to.y - from.y) >= minimumDrag
    }
}

// MARK: - 0.2: lines, caps, distances

/// How the end of a line is closed.
public enum LineCap: String, CaseIterable {
    case none, dot, bar
}

public extension Geometry {
    /// The end cap of a line at `end` (the line comes from `other`).
    /// `.dot`: a circle centred on the end, radius = 1.5 × the stroke width.
    /// `.bar`: a short stroke across the line at the end, 4 × the stroke width long, square to the line.
    /// `.none`: nothing.
    enum CapShape: Equatable {
        case none
        case dot(centre: MarkPoint, radius: Double)
        case bar(MarkPoint, MarkPoint)
    }

    static func capShape(_ cap: LineCap, end: MarkPoint, other: MarkPoint, strokeWidth: Double) -> CapShape {
        switch cap {
        case .none: return .none
        case .dot: return .dot(centre: end, radius: strokeWidth * 1.5)
        case .bar:
            let dx = end.x - other.x, dy = end.y - other.y
            let len = (dx * dx + dy * dy).squareRoot()
            guard len > 0 else { return .none }
            let half = strokeWidth * 2
            let nx = -dy / len * half, ny = dx / len * half
            return .bar(MarkPoint(end.x + nx, end.y + ny), MarkPoint(end.x - nx, end.y - ny))
        }
    }

    /// The shortest distance from a point to a line segment (used to click a line or arrow).
    static func distance(from p: MarkPoint, toSegment a: MarkPoint, _ b: MarkPoint) -> Double {
        let dx = b.x - a.x, dy = b.y - a.y
        let l2 = dx * dx + dy * dy
        guard l2 > 0 else { return ((p.x - a.x) * (p.x - a.x) + (p.y - a.y) * (p.y - a.y)).squareRoot() }
        let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / l2))
        let px = a.x + t * dx, py = a.y + t * dy
        return ((p.x - px) * (p.x - px) + (p.y - py) * (p.y - py)).squareRoot()
    }

    /// A point turned by `angle` radians round `centre`.
    static func rotate(_ p: MarkPoint, around c: MarkPoint, by angle: Double) -> MarkPoint {
        let s = sin(angle), co = cos(angle)
        let dx = p.x - c.x, dy = p.y - c.y
        return MarkPoint(c.x + dx * co - dy * s, c.y + dx * s + dy * co)
    }
}

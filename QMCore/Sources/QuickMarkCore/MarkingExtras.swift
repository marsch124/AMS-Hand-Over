import Foundation

// 0.43 (17 Dec 2026): his eleven picks — marker, hide styles, focus (spotlight, magnifier), tick and cross,
// remembered text choices, recent words, line-up guides.

/// Pen or Marker (a see-through highlighter stroke).
public enum MarkerRule {
    /// A marker stroke is four times as wide as the pen's thickness (thin 8, medium 16, thick 28 points).
    public static func width(penPoints: Double) -> Double { penPoints * 4 }
    /// How see-through it is: the words under it stay readable.
    public static let opacity = 0.4
}

/// How Hide makes a spot unreadable.
public enum HideStyle: String, CaseIterable {
    case mosaic, blur, solid
    public var title: String { switch self { case .mosaic: return "Mosaic"; case .blur: return "Blur"; case .solid: return "Solid" } }
    /// Blur strength in picture pixels: strong enough that words cannot be read — at least 14 px,
    /// a third of the hidden spot's height (big type in a tall spot), and grows with the picture.
    public static func blurRadius(pictureWidth: Int, spotHeight: Int) -> Double {
        max(14, Double(spotHeight) / 3, Double(pictureWidth) / 60)
    }
}

/// The Focus tool: darken everything else, or a round lens that shows a spot bigger.
public enum FocusKind: String, CaseIterable {
    case spotlight, magnifier
    public var title: String { self == .spotlight ? "Spotlight" : "Magnifier" }
    /// How dark the rest of the picture gets around a spotlight.
    public static let dim = 0.5
    /// How much bigger the magnifier shows the spot under it.
    public static let zoom = 2.0
    /// A magnifier is at least this big across (points), also after a plain click.
    public static let smallestLens = 60.0
}

/// 0.44: where a new Magnifier sits. The drag runs from the spot to where the lens should be (like the Info box).
/// A click or a short drag (up to `besideRadius`) puts the lens over the spot, as wide as the drag, as before;
/// a longer drag puts a lens of `besideRadius` at the drag's end, beside the spot, with a thin line to it.
public enum LensRule {
    /// The radius of a lens put beside its spot (points): it shows a spot 60 points across, twice as big.
    public static let besideRadius = 60.0
    public struct Placement: Equatable {
        public let centre: (x: Double, y: Double), radius: Double, beside: Bool
        public static func == (a: Placement, b: Placement) -> Bool {
            a.centre.x == b.centre.x && a.centre.y == b.centre.y && a.radius == b.radius && a.beside == b.beside
        }
    }
    /// `picture` (width, height): a lens beside its spot is kept on the picture (in the middle when the picture is too small for it).
    public static func place(spot: (x: Double, y: Double), end: (x: Double, y: Double), picture: (w: Double, h: Double)? = nil) -> Placement {
        let d = ((end.x - spot.x) * (end.x - spot.x) + (end.y - spot.y) * (end.y - spot.y)).squareRoot()
        if d <= besideRadius { return Placement(centre: spot, radius: max(FocusKind.smallestLens / 2, d), beside: false) }
        var c = end
        if let p = picture {
            let r = besideRadius
            c.x = p.w < 2 * r ? p.w / 2 : min(max(c.x, r), p.w - r)
            c.y = p.h < 2 * r ? p.h / 2 : min(max(c.y, r), p.h - r)
        }
        return Placement(centre: c, radius: besideRadius, beside: true)
    }
    /// The spot is always on the picture (a drag or handle beyond the edge stops at it).
    public static func onPicture(_ p: (x: Double, y: Double), picture: (w: Double, h: Double)) -> (x: Double, y: Double) {
        (min(max(p.x, 0), picture.w), min(max(p.y, 0), picture.h))
    }
    /// The spot as saved in history ("x,y"); a record without it (before 0.44) is a lens over its own spot.
    public static func spotText(x: Double, y: Double) -> String { "\(x),\(y)" }
    public static func spot(from s: String) -> (x: Double, y: Double)? {
        let p = s.split(separator: ",").compactMap { Double($0) }
        guard p.count == 2, p.allSatisfy(\.isFinite) else { return nil }
        return (p[0], p[1])
    }
    /// Where the line leaves the lens toward the spot: on the ring, facing it. Nil when the spot is under the lens (no line).
    public static func lineStart(centre: (x: Double, y: Double), radius: Double, spot: (x: Double, y: Double)) -> (x: Double, y: Double)? {
        let dx = spot.x - centre.x, dy = spot.y - centre.y, d = (dx * dx + dy * dy).squareRoot()
        guard d > radius else { return nil }
        return (centre.x + dx / d * radius, centre.y + dy / d * radius)
    }
}

/// Counter can also put a tick or a cross instead of the next number.
public enum StampKind: String, CaseIterable {
    case numbers, letters, tick, cross
    public var label: String? { switch self { case .tick: return "\u{2713}"; case .cross: return "\u{2715}"; default: return nil } }
    public var isStamp: Bool { label != nil }
}

/// The Text tool's choices, kept for the next picture and after a restart (before 0.43 every picture began with M, Bold, no box).
public struct TextChoices: Equatable {
    public var box = false, bold = true, follows = false, outline = false
    public var size = "medium"
    public init() {}
    static let key = "text.choices"
    public static var keyName: String { key }
    public static func load(from d: UserDefaults) -> TextChoices {
        var c = TextChoices()
        guard let v = d.dictionary(forKey: key) else { return c }
        c.box = v["box"] as? Bool ?? c.box; c.bold = v["bold"] as? Bool ?? c.bold
        c.follows = v["follows"] as? Bool ?? c.follows; c.outline = v["outline"] as? Bool ?? c.outline
        c.size = v["size"] as? String ?? c.size
        return c
    }
    public func save(to d: UserDefaults) {
        d.set(["box": box, "bold": bold, "follows": follows, "outline": outline, "size": size], forKey: Self.key)
    }
}

/// The last words typed with the Text tool, newest first, to put in again with one click.
public enum RecentWords {
    public static let key = "text.recent"
    public static let keep = 8
    public static let longest = 60
    public static func adding(_ words: String, to list: [String]) -> [String] {
        let w = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !w.isEmpty, w.count <= longest else { return list }
        return Array(([w] + list.filter { $0.caseInsensitiveCompare(w) != .orderedSame }).prefix(keep))
    }
}

/// While a mark is moved, its left, middle and right (or top, middle, bottom) lock onto another mark's
/// when they come within a few points; a thin line shows it.
public enum AlignGuide {
    /// `moving`: the moved mark's three positions on one axis; `others`: every other mark's three.
    /// Returns how far to shift so the nearest pair lines up, and where the line is — or nil when nothing is near.
    public static func snap(moving: [Double], others: [[Double]], tolerance: Double) -> (shift: Double, at: Double)? {
        var best: (shift: Double, at: Double)?
        for o in others { for a in o { for m in moving {
            let d = a - m
            if abs(d) <= tolerance, abs(d) < abs(best?.shift ?? .infinity) { best = (d, a) }
        } } }
        return best
    }
}

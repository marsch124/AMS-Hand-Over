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

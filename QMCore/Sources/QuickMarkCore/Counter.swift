import Foundation

/// Numbered circles: 1, 2, 3 … or letters A, B, C …
public enum CounterStyle: String, CaseIterable {
    case numbers, letters
}

/// The running number of the Counter tool. A plain value: the editor keeps a copy with every undo step,
/// so ⌘Z gives the mark back AND steps the next number back.
public struct CounterSequence: Equatable {
    public var style: CounterStyle
    /// The number (1 = first) the next circle will carry.
    public var next: Int

    public init(style: CounterStyle = .numbers, start: Int = 1) {
        self.style = style
        self.next = max(1, start)
    }

    /// 1 → "1" or "A"; 26 → "Z"; 27 → "AA" (letters go on like spreadsheet columns).
    public static func label(_ n: Int, style: CounterStyle) -> String {
        guard style == .letters else { return String(max(1, n)) }
        var n = max(1, n), s = ""
        while n > 0 {
            let r = (n - 1) % 26
            s = String(UnicodeScalar(UInt8(65 + r))) + s
            n = (n - 1) / 26
        }
        return s
    }

    /// The label for the next circle; the following one moves on by one.
    public mutating func take() -> String {
        let l = Self.label(next, style: style)
        next += 1
        return l
    }

    /// Changing the start number sets what the next circle carries (at least 1).
    public mutating func setStart(_ n: Int) { next = max(1, n) }
}

/// 0.33: the three sizes of a numbered circle (the thickness choice 7 8 9 means size for the Counter tool).
/// The bar's picker shows a circle for them, not a line (his ask, 11 Dec 2026).
public enum CounterSize {
    /// Radius in picture points of a new circle: small, medium, large.
    public static let radii: [Double] = [7, 9, 12]  // 0.34: a third smaller (was 10 / 13 / 18, his ask)
    /// Diameter in points of the circle sign in the bar and in its list: grows with the size.
    public static let signDiameters: [Double] = [7, 10, 13]
    /// Words in the list while Counter is chosen.
    public static let names = ["Small", "Medium", "Large"]

    public static func radius(_ index: Int) -> Double { radii[min(max(index, 0), 2)] }
    public static func signDiameter(_ index: Int) -> Double { signDiameters[min(max(index, 0), 2)] }
    /// The size closest to a circle's radius (a resized circle shows the nearest choice).
    public static func nearestIndex(radius: Double) -> Int {
        radii.indices.min { abs(radii[$0] - radius) < abs(radii[$1] - radius) } ?? 1
    }
}

/// 0.38: the picture in front of each file under "Last received" in the menu bar menu (his ask, 15 Dec 2026: larger).
public enum MenuThumb {
    /// Side of the picture in points: large 48 (0.38), small 20 (as 0.28 to 0.37). The choice is in Settings since 0.39.
    public static func side(large: Bool) -> Double { large ? 48 : 20 }
    /// Height of one row: the picture plus 3 points above and below.
    public static func row(large: Bool) -> Double { side(large: large) + 6 }
    /// Longest side of a picture under "Recent pictures": large 48, small 28 (as before 0.39).
    public static func recentSide(large: Bool) -> Double { large ? 48 : 28 }
}

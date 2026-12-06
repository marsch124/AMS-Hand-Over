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

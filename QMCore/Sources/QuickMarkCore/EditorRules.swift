import Foundation

/// The Hide tool: the part of the picture under the mark becomes coarse blocks (a mosaic, not a blur).
/// Shared with the iPhone: block size in picture pixels = max(10, the shorter side of the whole picture / 60).
public enum HideRule {
    public static func blockSize(pictureWidth: Int, pictureHeight: Int) -> Int {
        max(10, min(pictureWidth, pictureHeight) / 60)
    }

    /// The grid cells (columns and rows, counted from the picture's top left in blocks) that a rectangle in picture pixels touches.
    /// Blocks sit on the picture's own pixel grid, so the result is the same on screen and in the finished PNG.
    public static func cells(x: Int, y: Int, width: Int, height: Int, block: Int,
                             pictureWidth: Int, pictureHeight: Int) -> (cols: ClosedRange<Int>, rows: ClosedRange<Int>)? {
        let x0 = max(0, x), y0 = max(0, y)
        let x1 = min(pictureWidth, x + width), y1 = min(pictureHeight, y + height)
        guard x1 > x0, y1 > y0, block > 0 else { return nil }
        return (x0 / block ... (x1 - 1) / block, y0 / block ... (y1 - 1) / block)
    }
}

/// What happens when the words of a text mark have been changed in place.
public enum TextEditRule {
    public enum Outcome: Equatable { case unchanged, change(String), remove }
    public static func outcome(old: String, typed: String) -> Outcome {
        let s = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return .remove }
        return s == old ? .unchanged : .change(s)
    }
}

/// The pinned picture: at its own size, but at most 40 % of the screen's width and height.
public enum PinRule {
    public static func size(picture: (w: Double, h: Double), screen: (w: Double, h: Double)) -> (w: Double, h: Double) {
        guard picture.w > 0, picture.h > 0 else { return (1, 1) }
        let k = min(1, 0.4 * screen.w / picture.w, 0.4 * screen.h / picture.h)
        return (picture.w * k, picture.h * k)
    }
    /// Dragging the lower-right corner: the new width keeps the picture's shape (at least 60 points wide).
    public static func resized(width: Double, aspect: Double) -> (w: Double, h: Double) {
        let w = max(60, width)
        return (w, w / max(0.01, aspect))
    }
}

/// How wide the marking bar is: the wider of its two rows. Points are estimates of what the rows need; the bar
/// is never narrower than this, and grows if a row needs more.
public enum BarWidth {
    /// Top row: handle and edges, the shown tools, the divider, and room for the longest choices of a tool (Text, Select's hint).
    public static func top(showKeys: Bool, toolCount: Int) -> Double {
        37 + Double(toolCount) * (26 + (showKeys ? 9 : 0)) + 700   // 0.42: 470 → 620; 0.43: → 700 (Outline, Recent) for Text's Turn buttons
    }
    /// Bottom row: each shown button (its grey key's length in characters; 0 = no key), the zoom slider, Undo, Redo, Copy and Close.
    public static func bottom(showKeys: Bool, buttonKeyChars: [Int]) -> Double {
        func button(_ keyChars: Int) -> Double { 28 + (showKeys && keyChars > 0 ? 3 + 7 * Double(keyChars) : 0) }
        let buttons = buttonKeyChars.reduce(0) { $0 + button($1) }
        let fixed = 123.0                                   // zoom: symbol, slider, percent
            + (showKeys ? 18 + 3 + 14 : 18)                 // Undo
            + (showKeys ? 18 + 3 + 21 : 18)                 // Redo
            + (showKeys ? 31 + 3 + 14 : 31)                 // Copy
            + button(2)                                     // Close
        let count = Double(buttonKeyChars.count + 5)
        return 23 + buttons + fixed + 16 + 5 * count + 30   // 30: room to spare, so the row never squeezes
    }
    public static func width(showKeys: Bool, toolCount: Int, buttonKeyChars: [Int]) -> Double {
        max(top(showKeys: showKeys, toolCount: toolCount), bottom(showKeys: showKeys, buttonKeyChars: buttonKeyChars))
    }
}

/// Where ⌘S saves when no folder is chosen in Settings (0.29: Downloads, Quick Mark; before: Pictures, Quick Mark),
/// and the buttons that always sit at the right end of the bar's bottom row, in this order.
public enum SaveRules {
    public static let defaultFolderPath = "Downloads/Quick Mark"
    public static let defaultFolderName = "Downloads, Quick Mark"
    public static let rightEnd: [(name: String, key: String)] = [("Save", "\u{2318}S"), ("Copy", "\u{2318}C"), ("Close", "\u{2318}W")]
}

/// 0.30: the Info box — a see-through box with words and an optional thin line to the thing it explains.
public enum InfoBoxRule {
    /// White layer under the tint, so the words read on any picture; and the tint of the mark's colour on top.
    public static let frost = 0.72
    public static let tint = 0.16
    /// A drag shorter than this (points) is a click: a box without a line.
    public static let minLine = 10.0
    /// Where the line leaves the box (x, y, width, height) toward `tip`: the middle of the facing side,
    /// or the nearest corner when the point lies diagonally outside the box. Inside the box: the middle.
    public static func lineStart(box: (x: Double, y: Double, w: Double, h: Double), tip: (x: Double, y: Double)) -> (x: Double, y: Double) {
        let minX = box.x, maxX = box.x + box.w, minY = box.y, maxY = box.y + box.h
        let left = tip.x < minX, right = tip.x > maxX, above = tip.y < minY, below = tip.y > maxY
        let x = left ? minX : right ? maxX : box.x + box.w / 2
        let y = above ? minY : below ? maxY : box.y + box.h / 2
        if !left && !right && !above && !below { return (box.x + box.w / 2, box.y + box.h / 2) }
        if (left || right) && !(above || below) { return (x, box.y + box.h / 2) }
        if (above || below) && !(left || right) { return (box.x + box.w / 2, y) }
        return (x, y)
    }
}

/// 0.31: the small see-through tab on the marking bar's top right edge, naming the app Quick Mark belongs to.
public enum AppNameTab {
    public static let text = "AMS Hand Over app + Quick Mark"
    /// How much of the tab shows (the picture behind stays visible through it).
    public static let opacity = 0.85
}

/// 0.41: the tool picked when a picture opens. Numbers (the Counter tool) — before: Arrow.
/// On the Mac the Counter can be taken off the bar in Settings; then Arrow is picked as before.
public enum StartTool {
    public static func name(counterOnBar: Bool) -> String { counterOnBar ? "counter" : "arrow" }
}

import Foundation

public enum TextSize: String, CaseIterable {
    /// 0.37: XXS and XS added before S (his ask "I need smaller", 15 Dec 2026); saved by name, so old choices keep.
    case xxsmall, xsmall, small, medium, large
    public var letter: String {
        switch self { case .xxsmall: return "XXS"; case .xsmall: return "XS"; case .small: return "S"; case .medium: return "M"; case .large: return "L" }
    }
    public var basePoints: Double {
        switch self { case .xxsmall: return 8; case .xsmall: return 11; case .small: return 14; case .medium: return 18; case .large: return 28 }
    }
}

/// The three thicknesses of lines, arrows, outlines and the pen (points).
public enum Thickness: String, CaseIterable {
    case thin, medium, thick
    public var points: Double { switch self { case .thin: return 2; case .medium: return 4; case .thick: return 7 } }
}

/// 0.35: each tool remembers its own last size (thickness, or circle size for Counter) between pictures
/// and after a restart, like its colour (his ask, 11 Dec 2026). Missing or unreadable = Medium.
public enum ToolSize {
    public static func key(_ tool: String) -> String { "size.\(tool)" }
    public static func load(_ tool: String, from d: UserDefaults) -> Thickness {
        Thickness(rawValue: d.string(forKey: key(tool)) ?? "") ?? .medium
    }
    public static func save(_ t: Thickness, for tool: String, to d: UserDefaults) { d.set(t.rawValue, forKey: key(tool)) }
}

public enum TextSizing {
    /// The size of new text. With "size follows picture", the text grows and shrinks with the picture's width
    /// (800 points wide = normal; never below 0.75 × or above 2.5 ×).
    public static func points(_ size: TextSize, followsPicture: Bool, pictureWidth: Double) -> Double {
        guard followsPicture else { return size.basePoints }
        return size.basePoints * min(2.5, max(0.75, pictureWidth / 800))
    }
}

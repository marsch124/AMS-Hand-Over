import Foundation

public enum TextSize: String, CaseIterable {
    case small, medium, large
    public var letter: String { switch self { case .small: return "S"; case .medium: return "M"; case .large: return "L" } }
    public var basePoints: Double { switch self { case .small: return 14; case .medium: return 18; case .large: return 28 } }
}

/// The three thicknesses of lines, arrows, outlines and the pen (points).
public enum Thickness: String, CaseIterable {
    case thin, medium, thick
    public var points: Double { switch self { case .thin: return 2; case .medium: return 4; case .thick: return 7 } }
}

public enum TextSizing {
    /// The size of new text. With "size follows picture", the text grows and shrinks with the picture's width
    /// (800 points wide = normal; never below 0.75 × or above 2.5 ×).
    public static func points(_ size: TextSize, followsPicture: Bool, pictureWidth: Double) -> Double {
        guard followsPicture else { return size.basePoints }
        return size.basePoints * min(2.5, max(0.75, pictureWidth / 800))
    }
}

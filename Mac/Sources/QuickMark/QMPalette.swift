import SwiftUI
import AppKit

/// The colours of the app, each pleasing by day and by night. Never teal or cyan.
enum QMPalette {
    private static func dynamic(day: (CGFloat, CGFloat, CGFloat), night: (CGFloat, CGFloat, CGFloat)) -> Color {
        Color(nsColor: nsDynamic(day: day, night: night))
    }

    static func nsDynamic(day: (CGFloat, CGFloat, CGFloat), night: (CGFloat, CGFloat, CGFloat)) -> NSColor {
        NSColor(name: nil) { appearance in
            let c = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? night : day
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)
        }
    }

    /// Each tool has its own colour: arrow red, box orange, text blue.
    static let arrow = dynamic(day: (0.90, 0.16, 0.16), night: (1.0, 0.36, 0.34))
    static let box = dynamic(day: (0.85, 0.42, 0.0), night: (1.0, 0.62, 0.10))
    /// 0.30: the Info box tool: coral (indigo is Crop's, orange is Rectangle's).
    static let info = dynamic(day: (0.93, 0.40, 0.33), night: (1.0, 0.58, 0.50))
    static let text = dynamic(day: (0.0, 0.42, 0.95), night: (0.30, 0.64, 1.0))
    /// The app's own colour: light green. Accent, main button (always full colour), headings of the first pages.
    static let app = dynamic(day: (0.36, 0.70, 0.20), night: (0.55, 0.88, 0.40))
    static let appNS = nsDynamic(day: (0.36, 0.70, 0.20), night: (0.55, 0.88, 0.40))
    /// The main button (Copy / Done): always full colour.
    static let done = app
    /// The numbered circles of the guide pictures and lines (same colour in both).
    static let badge = Color(nsColor: badgeNS)
    static let badgeNS = NSColor(srgbRed: 0.16, green: 0.50, blue: 0.17, alpha: 1)
    static let line = dynamic(day: (0.20, 0.20, 0.24), night: (0.85, 0.85, 0.90))
    static let pen = dynamic(day: (0.55, 0.30, 0.85), night: (0.75, 0.55, 1.0))
    static let counter = dynamic(day: (0.88, 0.22, 0.50), night: (1.0, 0.50, 0.70))
    static let cropNS = nsDynamic(day: (0.30, 0.30, 0.60), night: (0.62, 0.62, 0.95))
    static let crop = dynamic(day: (0.30, 0.30, 0.60), night: (0.62, 0.62, 0.95))
    /// The Hide tool: brown (never teal).
    static let hide = dynamic(day: (0.59, 0.39, 0.24), night: (0.78, 0.59, 0.41))   // same as the iPhone's Palette.brown
    /// 0.43: the Focus tool (spotlight, magnifier): plum — not Pen's violet, not Counter's pink.
    static let focus = dynamic(day: (0.60, 0.22, 0.52), night: (0.88, 0.56, 0.80))
    static let undo = dynamic(day: (0.55, 0.25, 0.85), night: (0.78, 0.50, 1.0))

    /// The heading colour of each Settings page.
    static let general = app
    static let guide = dynamic(day: (0.0, 0.42, 0.95), night: (0.30, 0.64, 1.0))
    /// "Allowed" ticks.
    static let ok = dynamic(day: (0.10, 0.58, 0.20), night: (0.25, 0.82, 0.38))
    static let news = dynamic(day: (0.84, 0.23, 0.45), night: (1.0, 0.55, 0.71))
    static let amber = dynamic(day: (0.86, 0.55, 0.0), night: (1.0, 0.70, 0.16))
}

/// The six drawing colours. Each tool starts with its own (arrow red, rectangle orange, text blue).
enum MarkColour: String, CaseIterable, Identifiable {
    case red, orange, yellow, green, blue, black
    var id: String { rawValue }
    var name: String { rawValue.capitalized }
    var ns: NSColor {
        switch self {
        case .red: return NSColor(srgbRed: 0.93, green: 0.12, blue: 0.12, alpha: 1)
        case .orange: return NSColor(srgbRed: 1.0, green: 0.52, blue: 0.0, alpha: 1)
        case .yellow: return NSColor(srgbRed: 1.0, green: 0.80, blue: 0.0, alpha: 1)
        case .green: return NSColor(srgbRed: 0.10, green: 0.68, blue: 0.25, alpha: 1)
        case .blue: return NSColor(srgbRed: 0.0, green: 0.42, blue: 0.95, alpha: 1)
        case .black: return NSColor(srgbRed: 0.05, green: 0.05, blue: 0.05, alpha: 1)
        }
    }
    var swiftUI: Color { Color(nsColor: ns) }
}

/// The main button: always full colour, also in a window that is not in front.
struct MainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .padding(.horizontal, 12).padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 6).fill(QMPalette.app.opacity(configuration.isPressed ? 0.8 : 1)))
    }
}

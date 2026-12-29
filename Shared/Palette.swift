import SwiftUI
#if canImport(UIKit)
import UIKit
typealias PlatformColor = UIColor
#else
import AppKit
typealias PlatformColor = NSColor
#endif

/// The colours of both apps: each part has its own, pleasing by day and by night. Never teal or cyan.
enum Palette {
    private static func dynamic(_ day: (Double, Double, Double), _ night: (Double, Double, Double)) -> Color {
        #if canImport(UIKit)
        Color(uiColor: UIColor { t in
            let c = t.userInterfaceStyle == .dark ? night : day
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
        #else
        Color(nsColor: NSColor(name: nil) { a in
            let c = a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? night : day
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)
        })
        #endif
    }

    static let send = dynamic((0.04, 0.45, 0.24), (0.25, 0.74, 0.46))        // deep green: the app colour, the main button (Quick Mark is the light green)
    static let waiting = dynamic((0.85, 0.42, 0.0), (1.0, 0.62, 0.10))       // orange: on its way
    static let delivered = dynamic((0.20, 0.62, 0.20), (0.40, 0.85, 0.40))   // bright green: arrived
    static let problem = dynamic((0.82, 0.16, 0.16), (1.0, 0.42, 0.40))      // red: something went wrong
    static let folder = dynamic((0.55, 0.25, 0.85), (0.78, 0.50, 1.0))       // purple: the Mac's folder, settings
    static let guide = dynamic((0.35, 0.34, 0.84), (0.49, 0.48, 1.0))       // indigo: How it works
    static let news = dynamic((0.84, 0.23, 0.45), (1.0, 0.55, 0.71))         // pink: What's new
    static let mark = dynamic((0.0, 0.42, 0.90), (0.35, 0.62, 1.0))         // blue: Mark in the Share sheet
    static let note = dynamic((0.60, 0.20, 0.50), (0.92, 0.58, 0.84))         // plum: the note under a picture
    static let brown = dynamic((0.59, 0.39, 0.24), (0.78, 0.59, 0.41))
}

import Foundation

/// The rules for turning the captured area plus its marks into one picture.
public enum Flatten {
    /// The width of every stroke, in points. One width only.
    public static let strokeWidth = 4.0
    /// The size of typed text, in points.
    public static let textSize = 18.0

    /// The picture is as sharp as the screen was: its pixels are the captured pixels, never scaled.
    /// `points` is the size of the marked area on screen, `scale` the screen's pixels per point (2 on a Retina screen).
    public static func pixelSize(points: (width: Double, height: Double), scale: Double) -> (width: Int, height: Int) {
        (max(1, Int((points.width * scale).rounded())), max(1, Int((points.height * scale).rounded())))
    }

    /// The file name of a saved picture: "Quick Mark 2026-12-05 at 20.15.42.png". Seconds keep two pictures apart.
    public static func fileName(for date: Date, calendar: Calendar = Calendar(identifier: .gregorian), timeZone: TimeZone = .current) -> String {
        var cal = calendar
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return String(format: "Quick Mark %04d-%02d-%02d at %02d.%02d.%02d.png",
                      c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0, c.second ?? 0)
    }
}

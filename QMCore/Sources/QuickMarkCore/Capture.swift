import Foundation

/// The languages the user can pick for reading text out of a picture.
public enum TextLanguage: String, CaseIterable {
    case automatic, english, swedish, german
    public var title: String { switch self { case .automatic: return "Automatic"; case .english: return "English"; case .swedish: return "Swedish"; case .german: return "German" } }
    /// The language code for Apple's text reader.
    public var code: String? {
        switch self { case .automatic: return nil; case .english: return "en-US"; case .swedish: return "sv-SE"; case .german: return "de-DE" }
    }
}

public enum TextCaptureRule {
    /// The language list given to the text reader. Automatic (or a language this Mac's reader does not know) → empty list,
    /// which means "work it out from the picture".
    public static func recognitionLanguages(_ choice: TextLanguage, supported: [String]) -> [String] {
        guard let code = choice.code, supported.contains(code) else { return [] }
        return [code]
    }

    /// Translation goes to English, unless the text already is English: then to Swedish.
    public static func translationTarget(detected: String?) -> String {
        (detected ?? "").hasPrefix("en") ? "sv" : "en"
    }
}

/// The five things a key can start. Raw values are the names stored in the settings.
public enum CaptureAction: String, CaseIterable {
    case area, window, fullScreen, text, repeatArea
    /// 0.25: the History window (the key is the sixth; it stays last so the keys already set keep their place).
    case history
    public var title: String {
        switch self {
        case .area: return "Capture area"
        case .window: return "Capture window"
        case .fullScreen: return "Capture full screen"
        case .text: return "Text capture"
        case .repeatArea: return "Repeat last area"
        case .history: return "Open history"
        }
    }
}

/// A key and its modifiers. `modifiers` is a small bit set of our own: 1 control, 2 option, 4 command, 8 shift.
public struct KeyCombo: Equatable, Hashable {
    public static let control = 1, option = 2, command = 4, shift = 8
    public var keyCode: Int
    public var modifiers: Int
    public init(keyCode: Int, modifiers: Int) { self.keyCode = keyCode; self.modifiers = modifiers }
    /// A global key needs ⌃, ⌥ or ⌘ so it cannot steal ordinary typing.
    public var isUsable: Bool { modifiers & (KeyCombo.control | KeyCombo.option | KeyCombo.command) != 0 }
}

public enum KeyRule {
    public static let defaults: [CaptureAction: KeyCombo] = [
        .area: KeyCombo(keyCode: 12, modifiers: 3),        // ⌃⌥Q
        .window: KeyCombo(keyCode: 13, modifiers: 3),      // ⌃⌥W
        .fullScreen: KeyCombo(keyCode: 3, modifiers: 3),   // ⌃⌥F
        .text: KeyCombo(keyCode: 41, modifiers: 3),        // ⌃⌥Ö (0.19; was ⌃⌥T, which AMS Text Mate takes)
        .repeatArea: KeyCombo(keyCode: 15, modifiers: 3),  // ⌃⌥R
        .history: KeyCombo(keyCode: 4, modifiers: 3),      // ⌃⌥H (0.25)
    ]

    /// The action that already uses `combo` (other than `action`), if any.
    public static func conflict(_ combo: KeyCombo, for action: CaptureAction, in all: [CaptureAction: KeyCombo]) -> CaptureAction? {
        CaptureAction.allCases.first { $0 != action && all[$0] == combo }
    }
}

/// Links other apps (AMS Launch Mate) open to start something here: `amshandover://capture/area`, `amshandover://open`.
public enum HandOverLink: Equatable {
    case capture(CaptureAction)
    /// Show the app's window.
    case open
    /// 0.24: open a picture from Pictures › Hand Over history (its file name) with its marks still changeable.
    case history(String)
    /// 0.25: amshandover://history (no file name): the History window.
    case openHistory

    public static let scheme = "amshandover"

    /// nil for anything that is not one of our links (a dropped file, another app's link, an unknown word).
    public static func parse(_ url: URL) -> HandOverLink? {
        guard url.scheme?.lowercased() == scheme else { return nil }
        let host = (url.host ?? "").lowercased()
        let word = url.path.split(separator: "/").first.map { $0.lowercased() } ?? ""
        switch host {
        case "open": return .open
        case "history":
            // The whole rest of the path is the file name (it has spaces; never lowercased).
            let name = String(url.path.drop(while: { $0 == "/" }))
            if name.isEmpty { return .openHistory }
            guard !name.contains("/"), !name.hasPrefix(".") else { return nil }
            return .history(name)
        case "capture":
            switch word {
            case "", "area": return .capture(.area)
            case "window": return .capture(.window)
            case "full", "fullscreen", "screen": return .capture(.fullScreen)
            case "text": return .capture(.text)
            case "repeat", "again": return .capture(.repeatArea)
            default: return nil
            }
        default: return nil
        }
    }
}

/// 0.24: the copies of the newest captures in Pictures › Hand Over history, which AMS Launch Mate lists ("hist").
public enum ShotHistory {
    public static let keep = 40
    /// The hidden file in the folder: file name → editing session (the folder in the app's own History).
    public static let indexName = ".sessions.json"

    /// "Screenshot 2026-12-09 at 07.12.33.png" — from the moment the picture was taken.
    public static func fileName(for date: Date, timeZone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = timeZone
        f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return "Screenshot \(f.string(from: date)).png"
    }

    /// Two captures in the same second get " 2", " 3" … before ".png", unless the name already belongs to `session`.
    public static func freeName(_ name: String, session: String, index: [String: String]) -> String {
        var candidate = name
        var n = 2
        while let owner = index[candidate], owner != session {
            candidate = String(name.dropLast(4)) + " \(n).png"
            n += 1
        }
        return candidate
    }

    /// In step with the app's History: entries whose session is gone leave the index, and their files go.
    /// Files in the folder that the index does not know are left alone (the user may have put them there).
    public static func prune(index: [String: String], liveSessions: Set<String>) -> (index: [String: String], remove: [String]) {
        var kept: [String: String] = [:]
        var remove: [String] = []
        for (file, session) in index {
            if liveSessions.contains(session) { kept[file] = session } else { remove.append(file) }
        }
        return (kept, remove.sorted())
    }
}

/// 0.25: the History window — which pictures a search keeps, and how a picture's time reads.
public enum HistoryRules {
    public static let searchPlaceholder = "Find by the text in the picture"
    public static func reading(done: Int, total: Int) -> String { "Reading the pictures… \(done) of \(total)" }
    public static let columns = 4

    /// The words typed in the search field, folded (capitals and accents do not matter).
    public static func words(_ typed: String) -> [String] {
        fold(typed).split(separator: " ").map(String.init)
    }
    private static func fold(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
    }

    /// Every word stands somewhere in the picture's text. No words = every picture.
    public static func fits(text: String, words: [String]) -> Bool {
        let t = fold(text)
        return words.allSatisfy { t.contains($0) }
    }

    /// The text around the first word found, on one line (about `length` letters).
    public static func excerpt(text: String, words: [String], length: Int = 60) -> String {
        let flat = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let chars = Array(flat)
        guard chars.count > length else { return flat }
        let hit = words.lazy.compactMap { flat.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) }.first
        let at = hit.map { flat.distance(from: flat.startIndex, to: $0.lowerBound) } ?? 0
        let wl = hit.map { flat.distance(from: $0.lowerBound, to: $0.upperBound) } ?? 0
        let start = max(0, min(chars.count - length, at - max(0, length - wl) / 2))
        let end = min(chars.count, start + length)
        return (start > 0 ? "…" : "") + String(chars[start..<end]).trimmingCharacters(in: .whitespaces) + (end < chars.count ? "…" : "")
    }

    /// "Today 07:52", "Yesterday 16:40", "6 Dec 14:05".
    public static func when(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        var cal = calendar
        cal.locale = Locale(identifier: "en_GB")
        let f = DateFormatter()
        f.calendar = cal; f.timeZone = cal.timeZone; f.locale = Locale(identifier: "en_GB")
        f.dateFormat = "HH:mm"
        let time = f.string(from: date)
        if cal.isDate(date, inSameDayAs: now) { return "Today " + time }
        if let y = cal.date(byAdding: .day, value: -1, to: now), cal.isDate(date, inSameDayAs: y) { return "Yesterday " + time }
        f.dateFormat = "d MMM HH:mm"
        return f.string(from: date)
    }

    /// The choice after an arrow key: ← → one picture, ↑ ↓ one row; it stops at the ends (no wrap).
    public static func move(_ index: Int, by step: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return min(max(index + step, 0), count - 1)
    }
}

/// Timer capture choices in the menu (0.36: 1 second added; before 3 and 5 only).
public enum TimerCapture {
    public static let seconds = [1, 3, 5]
    /// Menu row name, e.g. "Area in 1 second", "Full screen in 3 seconds".
    public static func title(fullScreen: Bool, seconds s: Int) -> String {
        "\(fullScreen ? "Full screen" : "Area") in \(s) \(s == 1 ? "second" : "seconds")"
    }
    /// Menu tag: 100 + seconds for an area, 200 + seconds for the full screen.
    public static func tag(fullScreen: Bool, seconds s: Int) -> Int { (fullScreen ? 200 : 100) + s }
}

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
    public var title: String {
        switch self {
        case .area: return "Capture area"
        case .window: return "Capture window"
        case .fullScreen: return "Capture full screen"
        case .text: return "Text capture"
        case .repeatArea: return "Repeat last area"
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
            guard !name.isEmpty, !name.contains("/"), !name.hasPrefix(".") else { return nil }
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

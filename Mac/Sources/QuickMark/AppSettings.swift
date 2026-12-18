import Foundation
import AppKit
import QuickMarkCore

/// The settings of the app. Kept in the app's own preferences.
enum AppSettings {
    static let saveKey = "saveToFolder"
    static let soundKey = "soundOnCopy"
    static let aidSizeKey = "aidSize"
    static let aidCrosshairKey = "aidCrosshair"
    static let aidMagnifierKey = "aidMagnifier"
    static let borderKey = "borderShadow"
    static let languageKey = "textLanguage"
    static let lastAreaKey = "lastArea"
    /// 0.24: every capture is on the clipboard the moment it shows, and Esc copies the marks (on from the start).
    static let copyAtOnceKey = "copyAtOnce"
    /// Set after launch: false when macOS put the menu bar symbol off screen (a full menu bar or a hider).
    static var iconVisible = true
    static let showAtStartKey = "showAtStart"
    /// 0.20: the small grey keys beside the symbols of the marking bar.
    static let barKeysKey = "barShowKeys"
    /// 0.20: where the marking bar was dragged to ("x,y" on the screen); none = under the picture.
    static let barPlaceKey = "barPlace"
    /// 0.20: the bottom-row buttons that show (their keys always work).
    static func barButtonKey(_ b: BarButton) -> String { "barButton.\(b.rawValue)" }
    /// 0.21: the tools of the top row that show (Select always does; a hidden tool's key still works).
    static func barToolKey(_ t: Tool) -> String { "barTool.\(t.rawValue)" }
    static var barPlace: NSPoint? {
        get {
            guard let s = UserDefaults.standard.string(forKey: barPlaceKey) else { return nil }
            let n = s.split(separator: ",").compactMap { Double($0) }
            return n.count == 2 ? NSPoint(x: n[0], y: n[1]) : nil
        }
        set {
            if let p = newValue { UserDefaults.standard.set("\(p.x),\(p.y)", forKey: barPlaceKey) } else { UserDefaults.standard.removeObject(forKey: barPlaceKey) }
        }
    }
    static var showAtStart: Bool { UserDefaults.standard.bool(forKey: showAtStartKey) }

    static func register() {
        UserDefaults.standard.register(defaults: [
            saveKey: false, soundKey: true, aidSizeKey: true, aidCrosshairKey: false, aidMagnifierKey: false,
            borderKey: false, showAtStartKey: true, languageKey: TextLanguage.automatic.rawValue, barKeysKey: true,
            copyAtOnceKey: true,
        ])
        UserDefaults.standard.register(defaults: Dictionary(uniqueKeysWithValues: BarButton.allCases.map { (barButtonKey($0), true) }))
        UserDefaults.standard.register(defaults: Dictionary(uniqueKeysWithValues: Tool.allCases.filter(\.hasBarSwitch).map { (barToolKey($0), true) }))
    }

    /// Done also saves a PNG in the Quick Mark folder (off from the start since 0.2).
    static var saveToFolder: Bool { UserDefaults.standard.bool(forKey: saveKey) }
    static var sound: Bool { UserDefaults.standard.bool(forKey: soundKey) }
    static var copyAtOnce: Bool { UserDefaults.standard.bool(forKey: copyAtOnceKey) }
    static var aidSize: Bool { UserDefaults.standard.bool(forKey: aidSizeKey) }
    static var aidCrosshair: Bool { UserDefaults.standard.bool(forKey: aidCrosshairKey) }
    static var aidMagnifier: Bool { UserDefaults.standard.bool(forKey: aidMagnifierKey) }
    static var border: Bool { UserDefaults.standard.bool(forKey: borderKey) }
    static var language: TextLanguage { TextLanguage(rawValue: UserDefaults.standard.string(forKey: languageKey) ?? "") ?? .automatic }

    /// 0.27.4: the folder ⌘S saves into, chosen in Settings (kept as a bookmark).
    /// 0.29: none chosen = ~/Downloads/Quick Mark (was ~/Pictures/Quick Mark).
    static let saveFolderBookmarkKey = "saveFolderBookmark"
    static let defaultFolderPath = SaveRules.defaultFolderPath
    static var defaultFolder: URL {
        // Real home (not the sandbox container), so the Pictures permission applies
        URL(fileURLWithPath: String(cString: getpwuid(getuid()).pointee.pw_dir)).appendingPathComponent(defaultFolderPath, isDirectory: true)
    }
    static var chosenFolder: URL? {
        guard let d = UserDefaults.standard.data(forKey: saveFolderBookmarkKey) else { return nil }
        var stale = false
        guard let u = try? URL(resolvingBookmarkData: d, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &stale) else { return nil }
        _ = u.startAccessingSecurityScopedResource()   // kept open while the app runs
        return u
    }
    static var folder: URL { chosenFolder ?? defaultFolder }

    /// 0.44.3: opens the Save folder in the Finder (made first if nothing was saved yet).
    static func showFolderInFinder() {
        let f = folder
        try? FileManager.default.createDirectory(at: f, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: f.path) {
            NSWorkspace.shared.open(f)
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([f.deletingLastPathComponent()])
        }
    }
    /// Short name for notes: "Downloads, Quick Mark" or the chosen folder's name.
    static var folderName: String { chosenFolder?.lastPathComponent ?? SaveRules.defaultFolderName }

    // MARK: Keys

    static func combo(_ a: CaptureAction) -> KeyCombo {
        if let s = UserDefaults.standard.string(forKey: "key.\(a.rawValue)") {
            let p = s.split(separator: ",").compactMap { Int($0) }
            if p.count == 2 { return KeyCombo(keyCode: p[0], modifiers: p[1]) }
        }
        return KeyRule.defaults[a]!
    }
    static func setCombo(_ c: KeyCombo, for a: CaptureAction) {
        UserDefaults.standard.set("\(c.keyCode),\(c.modifiers)", forKey: "key.\(a.rawValue)")
        NotificationCenter.default.post(name: .keysChanged, object: nil)
    }
    static func resetKeys() {
        CaptureAction.allCases.forEach { UserDefaults.standard.removeObject(forKey: "key.\($0.rawValue)") }
        NotificationCenter.default.post(name: .keysChanged, object: nil)
    }
    static var allCombos: [CaptureAction: KeyCombo] {
        Dictionary(uniqueKeysWithValues: CaptureAction.allCases.map { ($0, combo($0)) })
    }

    // MARK: Last area and tool colours

    static var lastArea: NSRect? {
        get {
            guard let s = UserDefaults.standard.string(forKey: lastAreaKey) else { return nil }
            let n = s.split(separator: ",").compactMap { Double($0) }
            return n.count == 4 ? NSRect(x: n[0], y: n[1], width: n[2], height: n[3]) : nil
        }
        set {
            if let r = newValue { UserDefaults.standard.set("\(r.minX),\(r.minY),\(r.width),\(r.height)", forKey: lastAreaKey) }
        }
    }

    static func colour(for tool: Tool) -> MarkColour {
        MarkColour(rawValue: UserDefaults.standard.string(forKey: "colour.\(tool.rawValue)") ?? "") ?? tool.defaultColour
    }
    static func setColour(_ c: MarkColour, for tool: Tool) { UserDefaults.standard.set(c.rawValue, forKey: "colour.\(tool.rawValue)") }
}

extension Notification.Name {
    static let keysChanged = Notification.Name("AMSQuickMarkKeysChanged")
}

/// How a key combination reads: "⌃ ⌥ Q".
enum KeyWords {
    static func name(_ c: KeyCombo) -> String {
        var s = ""
        if c.modifiers & KeyCombo.control != 0 { s += "⌃ " }
        if c.modifiers & KeyCombo.option != 0 { s += "⌥ " }
        if c.modifiers & KeyCombo.shift != 0 { s += "⇧ " }
        if c.modifiers & KeyCombo.command != 0 { s += "⌘ " }
        return s + keyName(c.keyCode)
    }

    static func keyName(_ code: Int) -> String {
        let names: [Int: String] = [
            0: "A", 11: "B", 8: "C", 2: "D", 14: "E", 3: "F", 5: "G", 4: "H", 34: "I", 38: "J", 40: "K", 37: "L", 46: "M",
            45: "N", 31: "O", 35: "P", 12: "Q", 15: "R", 1: "S", 17: "T", 32: "U", 9: "V", 13: "W", 7: "X", 16: "Y", 6: "Z",
            18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9", 29: "0",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
            49: "Space", 36: "Return", 48: "Tab", 24: "´", 27: "+", 33: "Å", 30: "¨", 41: "Ö", 39: "Ä", 43: ",", 47: ".", 44: "-", 42: "'", 50: "<", 10: "§",
        ]
        return names[code] ?? "Key \(code)"
    }

    static func combo(from event: NSEvent) -> KeyCombo {
        var m = 0
        let f = event.modifierFlags
        if f.contains(.control) { m |= KeyCombo.control }
        if f.contains(.option) { m |= KeyCombo.option }
        if f.contains(.command) { m |= KeyCombo.command }
        if f.contains(.shift) { m |= KeyCombo.shift }
        return KeyCombo(keyCode: Int(event.keyCode), modifiers: m)
    }
}

/// The buttons of the marking bar's bottom row that can be switched off (Save, Copy and Close always stay, at the right end; 0.29).
enum BarButton: String, CaseIterable, Identifiable {
    case send, photos, quickSend, drag, beautify, style, pin, settings
    var id: String { rawValue }
    var title: String {
        switch self {
        case .send: return "Send to iPhone"
        case .photos: return "To iPhone Photos"
        case .quickSend: return "Send to \(QuickSend.name)"
        case .drag: return "Drag picture"
        case .beautify: return "Beautify"
        case .style: return "Style"
        case .pin: return "Pin"
        case .settings: return "Settings"
        }
    }
    var symbol: String {
        switch self {
        case .send: return "iphone.and.arrow.forward"
        case .photos: return "photo.on.rectangle"
        case .quickSend: return "message"
        case .drag: return "rectangle.and.hand.point.up.left"
        case .beautify: return "sparkles"
        case .style: return "paintpalette"
        case .pin: return "pin"
        case .settings: return "gearshape"
        }
    }
}

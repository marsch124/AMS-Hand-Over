import Foundation

/// What an item is, as the phone tells the Mac (in the "<name>.handover-meta" file next to it).
public enum ItemKind: String, Codable, Sendable { case file, screenshot, text, link }

public struct ItemMeta: Codable, Equatable, Sendable {
    public var kind: ItemKind
    public var createdAt: Date
    public init(kind: ItemKind, createdAt: Date) { self.kind = kind; self.createdAt = createdAt }
    public static let suffix = ".handover-meta"
    public static func fileName(for inboxName: String) -> String { inboxName + suffix }
}

/// Rule: files go into one folder per day, named yyyy-MM-dd (2026-12-05).
public enum DayFolder {
    public static func name(for date: Date, timeZone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = timeZone
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}

/// Rule: a screenshot is renamed by its date: "Screenshot 2026-12-05 20.15.30.png". Other files keep their name.
public enum ScreenshotName {
    public static func isScreenshot(name: String, kind: ItemKind?) -> Bool {
        kind == .screenshot || ((kind == nil || kind == .file) && name.hasPrefix("Screenshot"))
    }
    public static func renamed(date: Date, ext: String, timeZone: TimeZone = .current) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = timeZone
        f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        let e = ext.isEmpty ? "png" : ext.lowercased()
        return "Screenshot \(f.string(from: date)).\(e)"
    }
}

public enum Route: Equatable, Sendable { case clipboard, folder }

public enum ItemRouting {
    /// Rule: text and links go straight onto the Mac clipboard; everything else goes into the day folder.
    public static func route(for kind: ItemKind) -> Route {
        (kind == .text || kind == .link) ? .clipboard : .folder
    }
    /// What the Mac treats an inbox item as: the phone's flag, else guessed from the name.
    public static func kind(name: String, meta: ItemMeta?) -> ItemKind {
        if let m = meta { return ScreenshotName.isScreenshot(name: name, kind: m.kind) ? .screenshot : m.kind }
        return name.hasPrefix("Screenshot") ? .screenshot : .file
    }
}

/// Rule: a failed send is tried again quietly 3 times (waits 1, 2, 4 seconds), then the error is shown.
public enum RetryPolicy {
    public static let retries = 3
    public static let delays: [Double] = [1, 2, 4]
    public static func run<T>(delays: [Double] = RetryPolicy.delays, sleep: (Double) -> Void = { Thread.sleep(forTimeInterval: $0) }, _ op: () throws -> T) throws -> T {
        var attempt = 0
        while true {
            do { return try op() } catch {
                if attempt >= retries { throw error }
                sleep(delays[min(attempt, delays.count - 1)])
                attempt += 1
            }
        }
    }
}

/// Rule: before sending a file larger than 100 MB, the phone asks Send or Cancel.
public enum BigFile {
    public static let warnBytes: Int64 = 100_000_000
    public static func needsWarning(size: Int64) -> Bool { size > warnBytes }
}

/// Rule: the Mac writes a heartbeat every minute; the phone shows how long ago it was.
public enum Heartbeat {
    public static let interval: TimeInterval = 60
    public static let freshSeconds: TimeInterval = 150
    public static func isFresh(lastSeen: Date?, now: Date) -> Bool {
        guard let d = lastSeen else { return false }
        return now.timeIntervalSince(d) <= freshSeconds
    }
    /// What a missing sign of life can mean (0.50). The other device cannot say more: its news travels through iCloud too.
    public static func away(name: String) -> String {
        name == "Mac" ? "It may be asleep, off or unable to reach iCloud. Files wait until it is back."
                      : "Files wait until Hand Over is opened on the \(name)."
    }
    public static func text(lastSeen: Date?, now: Date, name: String = "Mac") -> String {
        guard let d = lastSeen else { return "\(name) not seen yet" }
        let s = max(0, now.timeIntervalSince(d))
        if s < 60 { return "\(name) last seen just now" }
        if s < 3600 { return "\(name) last seen \(Int(s / 60)) min ago" }
        if s < 86400 { return "\(name) last seen \(Int(s / 3600)) h ago" }
        let days = Int(s / 86400)
        return "\(name) last seen \(days) day\(days == 1 ? "" : "s") ago"
    }
}

/// Rule: the Sent list keeps 30 days, then clears.
public enum History {
    public static let keepDays = 30
    public static func isExpired(_ date: Date, now: Date) -> Bool {
        now.timeIntervalSince(date) > Double(keepDays) * 86400
    }
}

/// Reads the text of a text or link item (a .webloc holds the web address).
public enum TextItem {
    public static func read(_ url: URL, kind: ItemKind) -> String? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        if kind == .link || url.pathExtension.lowercased() == "webloc",
           let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
           let u = plist["URL"] as? String { return u }
        return String(data: data, encoding: .utf8)
    }
}

/// Mac to several devices (iPhone and iPad): each device leaves a taken-mark next to an outbox file.
/// The file may go from iCloud once every device seen in the last 30 days has taken it.
public enum OutboxShare {
    public static let marker = ".taken-"
    public static func markName(for name: String, device: String) -> String { name + marker + device }
    public static func isMark(_ name: String) -> Bool { name.contains(marker) }
    /// Every device seen within 30 days must have taken the file (with the same size). No known device: keep it.
    public static func canRemove(size: Int64, taken: [String: Int64], devices: [String: Date], now: Date) -> Bool {
        let active = devices.filter { !History.isExpired($0.value, now: now) }.map(\.key)
        guard !active.isEmpty else { return false }
        return active.allSatisfy { taken[$0] == size }
    }
}

/// Which items from the Mac are new: listed now, but not yet in the seen set (the person has not left the app with them listed).
public enum NewFromMac {
    public static func unseen(current: [String], seen: Set<String>) -> Set<String> {
        Set(current).subtracting(seen)
    }
}

/// Rule (0.21): which arrivals are pictures that go onto the clipboard (and get "Mark" in the notification).
public enum PictureItem {
    public static let extensions: Set<String> = ["png", "jpg", "jpeg", "heic", "gif", "tiff"]
    public static func isPicture(name: String) -> Bool {
        extensions.contains((name as NSString).pathExtension.lowercased())
    }
}

/// Rule (0.21): names for what "Send clipboard to iPhone" sends. A picture is named like a screenshot by date;
/// text is a .txt file, the same kind of item the iPhone's Share sheet makes for text.
public enum ClipboardName {
    public static func picture(date: Date, timeZone: TimeZone = .current) -> String {
        ScreenshotName.renamed(date: date, ext: "png", timeZone: timeZone)
    }
    public static func text(date: Date, timeZone: TimeZone = .current) -> String {
        "Text " + String(ScreenshotName.renamed(date: date, ext: "txt", timeZone: timeZone).dropFirst("Screenshot ".count))
    }
}

/// Rule (0.21): which folders inside the Hand Over folder may go to the Bin: only names that are exactly a
/// `yyyy-MM-dd` day, and strictly more than 30 days before today. Anything else is never touched.
public enum DayFolderCleanup {
    public static let keepDays = 30
    /// Rule: the clean-up only runs in a folder that is itself called "Hand Over" (the default `~/Downloads/Hand Over`); any other chosen folder is left alone.
    public static func mayRun(inFolderNamed name: String) -> Bool { name == "Hand Over" }
    public static func toMove(names: [String], today: Date, timeZone: TimeZone = .current) -> [String] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = timeZone; f.dateFormat = "yyyy-MM-dd"; f.isLenient = false
        return names.filter { n in
            guard n.count == 10, n.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil,
                  let d = f.date(from: n), f.string(from: d) == n else { return false }
            let days = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: today)).day ?? 0
            return days > keepDays
        }
    }
}

/// Sent copies (0.21): the phone keeps a copy of every sent file up to 100 MB in its Caches for 7 days,
/// named by the Sent record's id, so a row can show a picture and offer "Send again".
public enum SentCopies {
    public static let maxBytes: Int64 = 100_000_000
    public static let keepDays = 7
    public static func shouldKeep(size: Int64) -> Bool { size > 0 && size <= maxBytes }
    /// Rule: a copy older than 7 days is cleared.
    public static func isExpired(_ date: Date, now: Date) -> Bool {
        now.timeIntervalSince(date) > Double(keepDays) * 86400
    }
    /// Where the copy of a record lives: `<folder>/<id>.<extension of the name>`.
    public static func url(in folder: URL, for r: SentRecord) -> URL {
        let ext = (r.name as NSString).pathExtension
        return folder.appendingPathComponent(ext.isEmpty ? r.id.uuidString : "\(r.id.uuidString).\(ext)")
    }
    /// Rule: a row may be sent again when its copy exists and this device sent it (the Sent list is shared with the other device).
    public static func canSendAgain(_ r: SentRecord, copyExists: Bool, device: String) -> Bool {
        copyExists && r.fromShown == device
    }
    /// Copies the file into the folder (best effort; a failure only means no "Send again").
    public static func keep(_ file: URL, for r: SentRecord, in folder: URL) {
        guard shouldKeep(size: r.size) else { return }
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let dest = url(in: folder, for: r)
        try? fm.removeItem(at: dest)
        try? fm.copyItem(at: file, to: dest)
        // The copy keeps the source's old dates otherwise; the 7 days count from now.
        let now = Date()
        try? fm.setAttributes([.creationDate: now, .modificationDate: now], ofItemAtPath: dest.path)
    }
    /// Clears copies older than 7 days (by the time they were made).
    public static func cleanUp(in folder: URL, now: Date = Date()) {
        let fm = FileManager.default
        for u in (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.creationDateKey])) ?? [] {
            let d = (try? u.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? now
            if isExpired(d, now: now) { try? fm.removeItem(at: u) }
        }
    }
}

/// Rules of the Share sheet (0.21): where a share goes, which pictures can be marked, and the words of the small note.
public enum ShareRule {
    /// Up to this many pictures can be marked one by one; more go at once.
    public static let maxMarkable = 10
    /// The target to use: the stored one if it is the Mac or this device's other device, else the Mac.
    public static func target(stored: String?, device: String) -> String {
        stored == DeviceKind.other(of: device) ? DeviceKind.other(of: device) : "Mac"
    }
    /// The record's `to`: nil for the Mac.
    public static func recordTo(_ target: String) -> String? { target == "Mac" ? nil : target }
    /// The offer screen is for 1 to 10 pictures, when everything shared is a picture.
    public static func offersMark(pictures: Int, shared: Int) -> Bool { pictures >= 1 && pictures == shared && pictures <= maxMarkable }
    /// The Share sheet's send buttons on the marking screen (0.37): the other device first, then the Mac.
    public static func sendTargets(device: String) -> [String] { [DeviceKind.other(of: device), "Mac"] }
    /// The SF Symbol on a send button: the device's own outline.
    public static func symbol(_ target: String) -> String {
        switch target { case "Mac": return "desktopcomputer"; case "iPad": return "ipad"; default: return "iphone" }
    }
    public static func sendingNote(_ target: String) -> String { "Sending to \(target)…" }
    /// While the share screen waits for iCloud to take the file off the device (0.22).
    public static let uploadingNote = "Putting it into iCloud…"
    public static func doneNote(sent: Int, of total: Int, target: String, waiting: Bool = false) -> String {
        // 0.49: still on this device, so not "handed over" yet.
        if waiting { return "Waiting to go to \(target)" }
        return total <= 1 || sent == total ? "Handed over to \(target)" : "Handed over \(sent) of \(total) to \(target)"
    }
}

/// The notice for things that arrived while the app was closed (0.21).
public enum ArrivalNotice {
    /// Rule: names listed now that were not announced before; sorted, each once. Hidden, partial, receipt, meta and taken-mark names never count.
    public static func newNames(current: [String], announced: Set<String>) -> [String] {
        let real = current.filter { n in
            !n.hasPrefix(".") && !n.hasSuffix(Receipt.suffix) && !n.hasSuffix(ItemMeta.suffix) && !OutboxShare.isMark(n)
        }
        return Array(Set(real).subtracting(announced)).sorted()
    }
    /// "From your Mac: Report.pdf" or "From your Mac: 2 new things"; two sources: "From your Mac and iPad: 3 new things".
    public static func message(groups: [(source: String, names: [String])]) -> String? {
        let g = groups.filter { !$0.names.isEmpty }
        guard !g.isEmpty else { return nil }
        let total = g.reduce(0) { $0 + $1.names.count }
        let who = g.map { $0.source }
        let from = who.count == 1 ? "From your \(who[0])" : "From your " + who.joined(separator: " and ")
        if total == 1 { return "\(from): \(g[0].names[0])" }
        return "\(from): \(total) new things"
    }
}

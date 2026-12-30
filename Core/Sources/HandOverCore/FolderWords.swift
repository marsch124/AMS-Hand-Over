import Foundation

/// 0.56: how the Settings page names the folder for received files.
public enum FolderWords {
    /// The place as Finder knows it: a sandboxed app sees Downloads through its own container.
    public static func real(_ path: String) -> String {
        path.replacingOccurrences(of: "/Library/Containers/[^/]+/Data(?=/Downloads(/|$))", with: "", options: .regularExpression)
    }

    /// In the Bin: a picked folder is still found there after it was thrown away.
    public static func inBin(_ path: String) -> Bool { path.contains("/.Trash/") || path.contains("/.Trashes/") }

    /// Short words for the place: "Downloads › Hand Over", "iCloud Drive › Inbox", "Backup Disk › Files".
    public static func short(_ path: String) -> String {
        var c = real(path).split(separator: "/").map(String.init)
        if c.first == "Users", c.count > 1 {
            c.removeFirst(c[1] == "Shared" || c.count == 2 ? 1 : 2)   // the home folder itself keeps its name
            if c.starts(with: ["Library", "Mobile Documents"]), c.count > 2 {
                // iCloud Drive itself, or an app's folder in it: "iCloud~md~obsidian/Documents" is Obsidian in Finder.
                let app = c[2] == "com~apple~CloudDocs" ? nil : c[2].split(separator: "~").last.map { $0.prefix(1).uppercased() + $0.dropFirst() }
                let skip = app != nil && c.count > 3 && c[3] == "Documents" ? 4 : 3
                c.replaceSubrange(0..<skip, with: ["iCloud Drive"] + (app.map { [$0] } ?? []))
            } else if c.starts(with: ["Library", "CloudStorage"]), c.count > 2 {
                // "Dropbox", "GoogleDrive-name@…": the service's name.
                c.replaceSubrange(0..<3, with: [String(c[2].prefix { $0 != "-" })])
            }
        } else if c.first == "Volumes", c.count > 1 { c.removeFirst() }
        return c.isEmpty ? "/" : c.joined(separator: " \u{203A} ")
    }
}

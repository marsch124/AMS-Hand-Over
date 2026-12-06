import AppKit

/// The last five finished pictures, kept in the app's own folder so the menu can reopen them.
enum Recents {
    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Recent", isDirectory: true)
    }

    struct Item { let url: URL; let date: Date }

    static func list() -> [Item] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files.filter { $0.pathExtension == "png" }
            .map { Item(url: $0, date: (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast) }
            .sorted { $0.date > $1.date }
    }

    /// One file per editing session: copying again replaces it. Only the newest five stay.
    static func store(_ png: Data, session: UUID) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? png.write(to: folder.appendingPathComponent("\(session.uuidString).png"))
        for old in list().dropFirst(5) { try? FileManager.default.removeItem(at: old.url) }
    }
}

import Foundation

public struct SentRecord: Codable, Identifiable, Equatable, Sendable {
    public enum Status: String, Codable, Sendable { case waiting, delivered }
    public var id: UUID
    public var name: String
    public var inboxName: String
    public var size: Int64
    public var sentAt: Date
    public var status: Status
    public var savedAs: String?
    public var deliveredAt: Date?
    public var kind: ItemKind?
    /// Which device sent it: "iPhone" or "iPad" (0.13). Older entries have none and were sent from the iPhone.
    public var from: String?
    /// Shown sender: entries from before 0.13 came from the iPhone (the only device then).
    public var fromShown: String { from ?? "iPhone" }
    /// Where it went: nil = the Mac; "iPad" or "iPhone" for a send between the two (0.15).
    public var to: String?
    public var toShown: String { to ?? "Mac" }
}

/// The kind of device this app runs on ("iPhone" or "iPad"); the app and the Share extension set it at start.
public enum DeviceKind {
    nonisolated(unsafe) public static var current = "iPhone"
    /// The other device of the pair: iPhone and iPad.
    public static func other(of kind: String) -> String { kind == "iPad" ? "iPhone" : "iPad" }
}

/// iPhone and iPad send to each other through their own folder in the iCloud container ("To iPad", "To iPhone"),
/// which works like the Mac's: an Inbox with meta and receipt files.
public enum DeviceChannel {
    public static func folderName(for kind: String) -> String { "To \(kind)" }
    public static func transport(root: URL, isICloud: Bool, to kind: String) -> FolderTransport {
        let t = FolderTransport(root: root.appendingPathComponent(folderName(for: kind), isDirectory: true), isICloud: isICloud)
        try? t.prepare()
        return t
    }
}

/// The phone's "Sent" list. It lives in the shared folder (Sent/), so the app and the Share extension see the same list.
public final class SentStore: @unchecked Sendable {
    private let transport: HandOverTransport
    /// Sends to the iPhone or iPad: their receipts are in that device's folder (key "iPad" or "iPhone").
    public var channels: [String: HandOverTransport] = [:]
    private var dir: URL { transport.root.appendingPathComponent("Sent", isDirectory: true) }
    private let fm = FileManager.default

    public init(transport: HandOverTransport) { self.transport = transport }

    public func load() -> [SentRecord] {
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        let urls = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        return urls.filter { $0.pathExtension == "json" }
            .compactMap { try? dec.decode(SentRecord.self, from: Data(contentsOf: $0)) }
            .sorted { $0.sentAt > $1.sentAt }
    }

    public func save(_ r: SentRecord) {
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        if let d = try? enc.encode(r) { try? CoordinatedFiles.write(d, to: dir.appendingPathComponent("\(r.id.uuidString).json")) }
    }

    public func remove(_ r: SentRecord) {
        CoordinatedFiles.remove(dir.appendingPathComponent("\(r.id.uuidString).json"))
    }

    /// Looks for receipts: a waiting file with a receipt is delivered; the receipt is then cleared away.
    @discardableResult
    public func refresh() -> [SentRecord] {
        var all = load()
        let now = Date()
        for r in all where History.isExpired(r.sentAt, now: now) { remove(r); (r.to.flatMap { channels[$0] } ?? transport).removeReceipt(for: r.inboxName) }
        all.removeAll { History.isExpired($0.sentAt, now: now) }
        for i in all.indices where all[i].status == .waiting {
            let t = all[i].to.flatMap { channels[$0] } ?? transport
            if let r = t.readReceipt(for: all[i].inboxName) {
                all[i].status = .delivered
                all[i].savedAs = r.savedAs
                all[i].deliveredAt = r.receivedAt
                save(all[i])
                t.removeReceipt(for: all[i].inboxName)
            }
        }
        return all
    }
}

public enum Sender {
    /// Copies one file into the inbox, checks the copy, writes a "Sent" entry, and only then (if asked)
    /// deletes the phone's own temporary file. On any error nothing is deleted.
    public static func send(file: URL, name: String? = nil, transport: HandOverTransport, store: SentStore, kind: ItemKind = .file, removeSourceAfter: Bool, to: String? = nil, keepCopyIn: URL? = nil, progress: (@Sendable (Double) -> Void)? = nil) throws -> SentRecord {
        let shown = name ?? file.lastPathComponent
        let scoped = file.startAccessingSecurityScopedResource()
        defer { if scoped { file.stopAccessingSecurityScopedResource() } }
        guard FileManager.default.isReadableFile(atPath: file.path) else { throw HandOverError.unreadable(shown) }
        let size = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
        let inboxName = try transport.put(from: file, name: shown, kind: kind, progress: progress)
        let record = SentRecord(id: UUID(), name: shown, inboxName: inboxName, size: size, sentAt: Date(), status: .waiting, savedAs: nil, deliveredAt: nil, kind: kind, from: DeviceKind.current, to: to)
        store.save(record)
        if let keepCopyIn { SentCopies.keep(file, for: record, in: keepCopyIn) }
        if removeSourceAfter { try? FileManager.default.removeItem(at: file) }
        return record
    }

    /// The same, but a failure is tried again quietly 3 times first (1, 2, 4 seconds apart). Run it off the main thread.
    public static func sendWithRetry(file: URL, name: String? = nil, transport: HandOverTransport, store: SentStore, kind: ItemKind = .file, removeSourceAfter: Bool, to: String? = nil, keepCopyIn: URL? = nil, progress: (@Sendable (Double) -> Void)? = nil) throws -> SentRecord {
        try RetryPolicy.run {
            try send(file: file, name: name, transport: transport, store: store, kind: kind, removeSourceAfter: removeSourceAfter, to: to, keepCopyIn: keepCopyIn, progress: progress)
        }
    }
}

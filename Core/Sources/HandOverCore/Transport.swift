import Foundation

/// One file waiting in the inbox.
public struct InboxEntry: Equatable, Sendable {
    /// The real name of the file (for a ".Name.icloud" placeholder: "Name").
    public var name: String
    /// Where the file is, or will be once downloaded.
    public var url: URL
    /// An iCloud placeholder: the content is not on this Mac yet.
    public var isPlaceholder: Bool
    /// iCloud says the content is fully here.
    public var isDownloaded: Bool
    public init(name: String, url: URL, isPlaceholder: Bool, isDownloaded: Bool) {
        self.name = name; self.url = url; self.isPlaceholder = isPlaceholder; self.isDownloaded = isDownloaded
    }
}

public enum Readiness: Equatable { case ignore, notReady, ready }

public enum InboxRules {
    /// The rule for half-uploaded files: only a finished, downloaded file is taken.
    /// Receipts and hidden or partial files are not files to take; placeholders and downloads under way wait.
    public static func readiness(_ e: InboxEntry) -> Readiness {
        if e.name.hasPrefix(".") || e.name.hasSuffix(Receipt.suffix) || e.name.hasSuffix(ItemMeta.suffix) || OutboxShare.isMark(e.name) { return .ignore }
        if e.isPlaceholder || !e.isDownloaded { return .notReady }
        return .ready
    }
}

/// The way files travel from the phone to the Mac: one folder with an Inbox inside.
public protocol HandOverTransport: Sendable {
    var root: URL { get }
    var inbox: URL { get }
    var isICloud: Bool { get }
    func prepare() throws
    func list() throws -> [InboxEntry]
    func startDownload(_ entry: InboxEntry)
    /// Copies a file into the inbox, checks the copy, and returns the name it has there.
    func put(from source: URL, name: String, kind: ItemKind, progress: (@Sendable (Double) -> Void)?) throws -> String
    func readMeta(for inboxName: String) -> ItemMeta?
    func removeMeta(for inboxName: String)
    /// The Mac's heartbeat (written every minute) and the phone's reading of it.
    func writeHeartbeat(_ date: Date)
    func readHeartbeat() -> Date?
    /// Mac to iPhone: the outbox.
    var outbox: URL { get }
    func putOutbox(from source: URL, name: String, progress: (@Sendable (Double) -> Void)?) throws -> String
    func listOutbox() throws -> [InboxEntry]
    func startDownloadOutbox(_ entry: InboxEntry)
    func removeOutbox(_ entry: InboxEntry)
    /// Several devices: who has taken an outbox file (device id to the size it took), and the devices seen.
    func markTaken(_ entry: InboxEntry, size: Int64, device: String)
    func takenBy(_ entry: InboxEntry) -> [String: Int64]
    func writeDevice(id: String, kind: String, date: Date)
    func readDevices() -> [String: Date]
    func readReceipt(for inboxName: String) -> Receipt?
    func writeReceipt(_ receipt: Receipt, for inboxName: String) throws
    func removeReceipt(for inboxName: String)
}

/// Implementation (a) and (b): both are a folder. The iCloud one is the folder inside the iCloud Drive container
/// (and knows about placeholders); the local one is a plain folder for tests and demos.
public final class FolderTransport: HandOverTransport, @unchecked Sendable {
    public let root: URL
    public let isICloud: Bool
    public var inbox: URL { root.appendingPathComponent("Inbox", isDirectory: true) }
    private let fm = FileManager.default

    public init(root: URL, isICloud: Bool) { self.root = root; self.isICloud = isICloud }

    public func prepare() throws {
        try fm.createDirectory(at: inbox, withIntermediateDirectories: true)
    }

    public func list() throws -> [InboxEntry] { try entries(in: inbox) }

    private func entries(in dir: URL) throws -> [InboxEntry] {
        let keys: [URLResourceKey] = [.ubiquitousItemDownloadingStatusKey]
        let urls = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: keys, options: [])
        return urls.map { u in
            let n = u.lastPathComponent
            if n.hasPrefix("."), n.hasSuffix(".icloud"), n.count > 8 {
                let real = String(n.dropFirst().dropLast(7))
                return InboxEntry(name: real, url: dir.appendingPathComponent(real), isPlaceholder: true, isDownloaded: false)
            }
            var done = true
            if isICloud, let st = try? u.resourceValues(forKeys: Set(keys)).ubiquitousItemDownloadingStatus {
                done = (st == .current)
            }
            return InboxEntry(name: n, url: u, isPlaceholder: false, isDownloaded: done)
        }
    }

    public func startDownload(_ entry: InboxEntry) {
        guard isICloud else { return }
        try? fm.startDownloadingUbiquitousItem(at: inbox.appendingPathComponent(entry.name))
    }

    public func put(from source: URL, name: String, kind: ItemKind, progress: (@Sendable (Double) -> Void)? = nil) throws -> String {
        try put(from: source, name: name, into: inbox, isInbox: true, kind: kind, progress: progress)
    }

    public func putOutbox(from source: URL, name: String, progress: (@Sendable (Double) -> Void)? = nil) throws -> String {
        try put(from: source, name: name, into: outbox, isInbox: false, kind: .file, progress: progress)
    }

    private func put(from source: URL, name: String, into dir: URL, isInbox: Bool, kind: ItemKind, progress: (@Sendable (Double) -> Void)?) throws -> String {
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        // The copy is made and checked outside the iCloud folder, then moved in by one coordinated move (0.22),
        // so iCloud never sees a half-written file and is told at once that a new one is there.
        let tmp = fm.temporaryDirectory.appendingPathComponent(".partial-\(UUID().uuidString)")
        do {
            try copyChunked(source, to: tmp, progress: progress)
        } catch {
            try? fm.removeItem(at: tmp)
            throw HandOverError.copyFailed(name)
        }
        guard fm.contentsEqual(atPath: source.path, andPath: tmp.path) else {
            try? fm.removeItem(at: tmp)
            throw HandOverError.notVerified(name)
        }
        // Rename into place. The name must be free (no file, no receipt of an earlier file of that name).
        for _ in 0..<50 {
            let final = NameClash.unique(name) { n in
                fm.fileExists(atPath: dir.appendingPathComponent(n).path)
                    || (isInbox && fm.fileExists(atPath: dir.appendingPathComponent(Receipt.fileName(for: n)).path))
            }
            // The flag goes in first, so the Mac never sees the file without it.
            if isInbox {
                let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
                if let d = try? enc.encode(ItemMeta(kind: kind, createdAt: Date())) { try? CoordinatedFiles.write(d, to: metaURL(final)) }
            }
            do {
                try CoordinatedFiles.move(tmp, to: dir.appendingPathComponent(final))
                progress?(1)
                return final
            } catch {
                if isInbox { CoordinatedFiles.remove(metaURL(final)) }
                // Only a taken name is worth another try with the next free name; any other failure ends here.
                let ns = error as NSError
                if ns.domain == NSCocoaErrorDomain && ns.code == NSFileWriteFileExistsError { continue }
                break
            }
        }
        try? fm.removeItem(at: tmp)
        throw HandOverError.copyFailed(name)
    }

    private func copyChunked(_ src: URL, to dst: URL, progress: (@Sendable (Double) -> Void)?) throws {
        let total = Double((try? src.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        guard fm.createFile(atPath: dst.path, contents: nil) else { throw CocoaError(.fileWriteUnknown) }
        let input = try FileHandle(forReadingFrom: src)
        let output = try FileHandle(forWritingTo: dst)
        defer { try? input.close(); try? output.close() }
        var done = 0.0
        while true {
            let finished: Bool = try autoreleasepool {
                guard let d = try input.read(upToCount: 4 << 20), !d.isEmpty else { return true }
                try output.write(contentsOf: d)
                done += Double(d.count)
                if total > 0 { progress?(min(0.99, done / total)) }
                return false
            }
            if finished { break }
        }
    }

    private func metaURL(_ n: String) -> URL { inbox.appendingPathComponent(ItemMeta.fileName(for: n)) }

    public func readMeta(for inboxName: String) -> ItemMeta? {
        guard let d = try? Data(contentsOf: metaURL(inboxName)) else { return nil }
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        return try? dec.decode(ItemMeta.self, from: d)
    }

    public func removeMeta(for inboxName: String) { CoordinatedFiles.remove(metaURL(inboxName)) }

    // Heartbeat
    private var heartbeatURL: URL { root.appendingPathComponent("heartbeat.json") }

    public func writeHeartbeat(_ date: Date) {
        try? fm.createDirectory(at: root, withIntermediateDirectories: true)
        if let d = try? JSONSerialization.data(withJSONObject: ["lastSeen": date.timeIntervalSince1970]) { try? CoordinatedFiles.write(d, to: heartbeatURL) }
    }

    public func readHeartbeat() -> Date? {
        guard let d = try? Data(contentsOf: heartbeatURL),
              let o = try? JSONSerialization.jsonObject(with: d) as? [String: Double], let t = o["lastSeen"] else { return nil }
        return Date(timeIntervalSince1970: t)
    }

    // Outbox (Mac to iPhone)
    public var outbox: URL { root.appendingPathComponent("Outbox", isDirectory: true) }

    public func listOutbox() throws -> [InboxEntry] {
        guard fm.fileExists(atPath: outbox.path) else { return [] }
        return try entries(in: outbox).filter { !$0.name.hasPrefix(".") }
    }

    public func startDownloadOutbox(_ entry: InboxEntry) {
        guard isICloud else { return }
        try? fm.startDownloadingUbiquitousItem(at: outbox.appendingPathComponent(entry.name))
    }

    public func removeOutbox(_ entry: InboxEntry) {
        CoordinatedFiles.remove(outbox.appendingPathComponent(entry.name))
        CoordinatedFiles.remove(outbox.appendingPathComponent(".\(entry.name).icloud"))
        for n in markNames(for: entry.name) { CoordinatedFiles.remove(outbox.appendingPathComponent(n)) }
    }

    /// The taken-marks of one outbox file (also their iCloud placeholders), as file names in the outbox.
    private func markNames(for name: String) -> [String] {
        let all = (try? fm.contentsOfDirectory(atPath: outbox.path)) ?? []
        let p = name + OutboxShare.marker
        return all.filter { $0.hasPrefix(p) || $0.hasPrefix("." + p) }
    }

    public func markTaken(_ entry: InboxEntry, size: Int64, device: String) {
        let u = outbox.appendingPathComponent(OutboxShare.markName(for: entry.name, device: device))
        if let d = try? JSONSerialization.data(withJSONObject: ["size": size]) { try? CoordinatedFiles.write(d, to: u) }
    }

    public func takenBy(_ entry: InboxEntry) -> [String: Int64] {
        var out: [String: Int64] = [:]
        let p = entry.name + OutboxShare.marker
        for n in markNames(for: entry.name) where n.hasPrefix(p) {
            let id = String(n.dropFirst(p.count))
            if let d = try? Data(contentsOf: outbox.appendingPathComponent(n)),
               let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let s = o["size"] as? NSNumber {
                out[id] = s.int64Value
            } else {
                // A mark still on its way through iCloud: ask for it, count it once it is here.
                try? fm.startDownloadingUbiquitousItem(at: outbox.appendingPathComponent(n))
            }
        }
        for n in markNames(for: entry.name) where n.hasPrefix("." + p) && n.hasSuffix(".icloud") {
            try? fm.startDownloadingUbiquitousItem(at: outbox.appendingPathComponent(String(n.dropFirst().dropLast(7))))
        }
        return out
    }

    // Devices (iPhone, iPad) that take files from the Mac
    private var devicesDir: URL { root.appendingPathComponent("Devices", isDirectory: true) }

    public func writeDevice(id: String, kind: String, date: Date) {
        try? fm.createDirectory(at: devicesDir, withIntermediateDirectories: true)
        if let d = try? JSONSerialization.data(withJSONObject: ["lastSeen": date.timeIntervalSince1970, "kind": kind]) {
            try? CoordinatedFiles.write(d, to: devicesDir.appendingPathComponent("\(id).json"))
        }
    }

    /// When a device of this kind ("iPhone", "iPad") last opened Hand Over, if ever.
    public func lastSeen(kind: String) -> Date? {
        var best: Date?
        for n in (try? fm.contentsOfDirectory(atPath: devicesDir.path)) ?? [] where n.hasSuffix(".json") && !n.hasPrefix(".") {
            guard let d = try? Data(contentsOf: devicesDir.appendingPathComponent(n)),
                  let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  o["kind"] as? String == kind, let t = o["lastSeen"] as? Double else { continue }
            let date = Date(timeIntervalSince1970: t)
            if best == nil || date > best! { best = date }
        }
        return best
    }

    public func readDevices() -> [String: Date] {
        var out: [String: Date] = [:]
        for n in (try? fm.contentsOfDirectory(atPath: devicesDir.path)) ?? [] {
            if n.hasPrefix("."), n.hasSuffix(".json.icloud") {
                try? fm.startDownloadingUbiquitousItem(at: devicesDir.appendingPathComponent(String(n.dropFirst().dropLast(7))))
                // Not here yet: counts as seen now, so the file waits for that device.
                out[String(n.dropFirst().dropLast(12))] = Date()
                continue
            }
            guard n.hasSuffix(".json") else { continue }
            let id = String(n.dropLast(5))
            if let d = try? Data(contentsOf: devicesDir.appendingPathComponent(n)),
               let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let t = o["lastSeen"] as? Double {
                out[id] = Date(timeIntervalSince1970: t)
            } else { out[id] = Date() }
        }
        return out
    }

    private func receiptURL(_ n: String) -> URL { inbox.appendingPathComponent(Receipt.fileName(for: n)) }

    public func readReceipt(for inboxName: String) -> Receipt? {
        guard let d = try? Data(contentsOf: receiptURL(inboxName)) else { return nil }
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        return try? dec.decode(Receipt.self, from: d)
    }

    public func writeReceipt(_ receipt: Receipt, for inboxName: String) throws {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        try CoordinatedFiles.write(enc.encode(receipt), to: receiptURL(inboxName))
    }

    public func removeReceipt(for inboxName: String) { CoordinatedFiles.remove(receiptURL(inboxName)) }
}

public enum TransportFactory {
    public static let containerID = "iCloud.com.schabbauer.AMSHandOver"

    /// A plain local folder if one is asked for (environment HANDOVER_LOCAL_ROOT or launch argument
    /// "-handoverLocalRoot <folder>"), else `fallbackLocal` (dev builds), else nil.
    public static func localRoot(fallbackLocal: URL?) -> URL? {
        if let p = ProcessInfo.processInfo.environment["HANDOVER_LOCAL_ROOT"], !p.isEmpty { return URL(fileURLWithPath: p) }
        if let p = UserDefaults.standard.string(forKey: "handoverLocalRoot"), !p.isEmpty { return URL(fileURLWithPath: p) }
        return fallbackLocal
    }

    /// The transport to use now: the local folder when asked for, otherwise the iCloud container.
    public static func make(fallbackLocal: URL?) async throws -> FolderTransport {
        if let local = localRoot(fallbackLocal: fallbackLocal) {
            let t = FolderTransport(root: local, isICloud: false)
            try t.prepare()
            return t
        }
        let url: URL? = await Task.detached { FileManager.default.url(forUbiquityContainerIdentifier: containerID) }.value
        guard let url else { throw HandOverError.iCloudUnavailable }
        let t = FolderTransport(root: url.appendingPathComponent("Documents", isDirectory: true), isICloud: true)
        try t.prepare()
        return t
    }
}

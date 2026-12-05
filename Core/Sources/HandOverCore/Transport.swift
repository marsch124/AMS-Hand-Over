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
        if e.name.hasPrefix(".") || e.name.hasSuffix(Receipt.suffix) { return .ignore }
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
    func put(from source: URL, name: String) throws -> String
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

    public func list() throws -> [InboxEntry] {
        let keys: [URLResourceKey] = [.ubiquitousItemDownloadingStatusKey]
        let urls = try fm.contentsOfDirectory(at: inbox, includingPropertiesForKeys: keys, options: [])
        return urls.map { u in
            let n = u.lastPathComponent
            if n.hasPrefix("."), n.hasSuffix(".icloud"), n.count > 8 {
                let real = String(n.dropFirst().dropLast(7))
                return InboxEntry(name: real, url: inbox.appendingPathComponent(real), isPlaceholder: true, isDownloaded: false)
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

    public func put(from source: URL, name: String) throws -> String {
        try prepare()
        let tmp = inbox.appendingPathComponent(".partial-\(UUID().uuidString)")
        do {
            try fm.copyItem(at: source, to: tmp)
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
                fm.fileExists(atPath: inbox.appendingPathComponent(n).path)
                    || fm.fileExists(atPath: inbox.appendingPathComponent(Receipt.fileName(for: n)).path)
            }
            do {
                try fm.moveItem(at: tmp, to: inbox.appendingPathComponent(final))
                return final
            } catch { continue }
        }
        try? fm.removeItem(at: tmp)
        throw HandOverError.copyFailed(name)
    }

    private func receiptURL(_ n: String) -> URL { inbox.appendingPathComponent(Receipt.fileName(for: n)) }

    public func readReceipt(for inboxName: String) -> Receipt? {
        guard let d = try? Data(contentsOf: receiptURL(inboxName)) else { return nil }
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        return try? dec.decode(Receipt.self, from: d)
    }

    public func writeReceipt(_ receipt: Receipt, for inboxName: String) throws {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        try enc.encode(receipt).write(to: receiptURL(inboxName), options: .atomic)
    }

    public func removeReceipt(for inboxName: String) { try? fm.removeItem(at: receiptURL(inboxName)) }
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

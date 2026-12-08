import Foundation

public struct Received: Equatable, Sendable {
    public var name: String
    /// Where the file is now; nil for text and links, which went to the clipboard.
    public var url: URL?
    public var kind: ItemKind = .file
    public var text: String?
    /// The name shown in lists: the name it was saved as.
    public var shownName: String { url?.lastPathComponent ?? name }
}

public struct ScanResult: Sendable {
    public var received: [Received] = []
    /// Files seen but not finished (placeholders, downloads under way).
    public var waiting = 0
    public var errors: [String] = []
}

/// The Mac side: takes finished files out of the inbox into the destination folder and writes the receipt.
public final class Receiver: @unchecked Sendable {
    private let transport: HandOverTransport
    private let destination: () -> URL
    private let textSink: ((String) -> Void)?
    private let now: () -> Date
    private let lock = NSLock()
    private let fm = FileManager.default

    /// `textSink` puts text and links on the clipboard (the Mac app passes it in); without it they are saved as files.
    public init(transport: HandOverTransport, destination: @escaping () -> URL, textSink: ((String) -> Void)? = nil, now: @escaping () -> Date = { Date() }) {
        self.transport = transport; self.destination = destination; self.textSink = textSink; self.now = now
    }

    public func scan() -> ScanResult {
        lock.lock(); defer { lock.unlock() }
        var result = ScanResult()
        do { try transport.prepare() } catch { result.errors.append("The inbox could not be opened."); return result }
        let entries: [InboxEntry]
        do { entries = try transport.list() } catch { result.errors.append("The inbox could not be read."); return result }
        let dest = destination()
        for e in entries.sorted(by: { $0.name < $1.name }) {
            switch InboxRules.readiness(e) {
            case .ignore: continue
            case .notReady:
                transport.startDownload(e)
                result.waiting += 1
            case .ready:
                let meta = transport.readMeta(for: e.name)
                let kind = ItemRouting.kind(name: e.name, meta: meta)
                if ItemRouting.route(for: kind) == .clipboard, let sink = textSink, let text = TextItem.read(e.url, kind: kind) {
                    // Straight onto the clipboard; the inbox file goes only after that.
                    sink(text)
                    CoordinatedFiles.remove(e.url)
                    try? transport.writeReceipt(Receipt(name: e.name, savedAs: "Clipboard", receivedAt: now()), for: e.name)
                    transport.removeMeta(for: e.name)
                    result.received.append(Received(name: e.name, url: nil, kind: kind, text: text))
                    continue
                }
                do {
                    // One folder per day; a screenshot is renamed by its date, other files keep their name.
                    let day = dest.appendingPathComponent(DayFolder.name(for: now()), isDirectory: true)
                    try fm.createDirectory(at: day, withIntermediateDirectories: true)
                    let wanted = kind == .screenshot
                        ? ScreenshotName.renamed(date: meta?.createdAt ?? now(), ext: (e.name as NSString).pathExtension)
                        : e.name
                    let target = try move(e, as: wanted, into: day)
                    try? transport.writeReceipt(Receipt(name: e.name, savedAs: target.lastPathComponent, receivedAt: now()), for: e.name)
                    transport.removeMeta(for: e.name)
                    result.received.append(Received(name: e.name, url: target, kind: kind, text: nil))
                } catch {
                    // The file stays in the inbox and is tried again at the next scan: nothing is lost.
                    result.errors.append("\"\(e.name)\" could not be moved: \(error.localizedDescription)")
                }
            }
        }
        return result
    }

    /// Moves without ever overwriting: if the name is taken (or taken while we move), the next free " 2", " 3" is used.
    private func move(_ e: InboxEntry, as wanted: String, into dest: URL) throws -> URL {
        var lastError: Error?
        for _ in 0..<50 {
            let name = NameClash.unique(wanted) { fm.fileExists(atPath: dest.appendingPathComponent($0).path) }
            let target = dest.appendingPathComponent(name)
            var coordError: NSError?
            var moveError: Error?
            NSFileCoordinator().coordinate(writingItemAt: e.url, options: .forMoving, writingItemAt: target, options: .forReplacing, error: &coordError) { src, dst in
                // A file that appeared since the check must survive: refuse and pick the next name.
                if fm.fileExists(atPath: dst.path) { moveError = CocoaError(.fileWriteFileExists); return }
                do { try fm.moveItem(at: src, to: dst) } catch { moveError = error }
            }
            if let coordError { lastError = coordError; continue }
            if let moveError {
                if (moveError as? CocoaError)?.code == .fileWriteFileExists { lastError = moveError; continue }
                throw moveError
            }
            return target
        }
        throw lastError ?? CocoaError(.fileWriteUnknown)
    }
}

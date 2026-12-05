import Foundation

public struct Received: Equatable, Sendable {
    public var name: String
    public var url: URL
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
    private let lock = NSLock()
    private let fm = FileManager.default

    public init(transport: HandOverTransport, destination: @escaping () -> URL) {
        self.transport = transport; self.destination = destination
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
                do {
                    try fm.createDirectory(at: dest, withIntermediateDirectories: true)
                    let target = try move(e, into: dest)
                    try? transport.writeReceipt(Receipt(name: e.name, savedAs: target.lastPathComponent, receivedAt: Date()), for: e.name)
                    result.received.append(Received(name: e.name, url: target))
                } catch {
                    // The file stays in the inbox and is tried again at the next scan: nothing is lost.
                    result.errors.append("\"\(e.name)\" could not be moved: \(error.localizedDescription)")
                }
            }
        }
        return result
    }

    /// Moves without ever overwriting: if the name is taken (or taken while we move), the next free " 2", " 3" is used.
    private func move(_ e: InboxEntry, into dest: URL) throws -> URL {
        var lastError: Error?
        for _ in 0..<50 {
            let name = NameClash.unique(e.name) { fm.fileExists(atPath: dest.appendingPathComponent($0).path) }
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

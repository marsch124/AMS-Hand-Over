import XCTest
@testable import HandOverCore

final class RuleTests: XCTestCase {
    private func tempRoot() -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("handover-test-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    // Rule: name clash adds " 2", " 3" before the extension.
    func testNameClash() {
        let taken: Set<String> = ["Report.pdf", "Report 2.pdf"]
        XCTAssertEqual(NameClash.unique("Report.pdf") { taken.contains($0) }, "Report 3.pdf")
        XCTAssertEqual(NameClash.unique("Notes") { $0 == "Notes" }, "Notes 2")
    }

    // Rule: a half-uploaded file (placeholder, still downloading, partial) is skipped; a finished one is taken.
    func testHalfUploadedSkipped() {
        let u = URL(fileURLWithPath: "/x")
        XCTAssertEqual(InboxRules.readiness(InboxEntry(name: "A.pdf", url: u, isPlaceholder: true, isDownloaded: false)), .notReady)
        XCTAssertEqual(InboxRules.readiness(InboxEntry(name: "A.pdf", url: u, isPlaceholder: false, isDownloaded: false)), .notReady)
        XCTAssertEqual(InboxRules.readiness(InboxEntry(name: ".partial-1", url: u, isPlaceholder: false, isDownloaded: true)), .ignore)
        XCTAssertEqual(InboxRules.readiness(InboxEntry(name: "A.pdf.receipt", url: u, isPlaceholder: false, isDownloaded: true)), .ignore)
        XCTAssertEqual(InboxRules.readiness(InboxEntry(name: "A.pdf", url: u, isPlaceholder: false, isDownloaded: true)), .ready)
    }

    // Rule: the Mac writes a receipt, and the phone then shows the file as delivered.
    func testReceipt() throws {
        let root = tempRoot(), dest = tempRoot()
        let t = FolderTransport(root: root, isICloud: false)
        let src = tempRoot().appendingPathComponent("Photo.heic")
        try Data("pic".utf8).write(to: src)
        let store = SentStore(transport: t)
        let rec = try Sender.send(file: src, transport: t, store: store, removeSourceAfter: true)
        XCTAssertEqual(rec.status, .waiting)
        XCTAssertFalse(FileManager.default.fileExists(atPath: src.path), "the phone's temp copy goes only after the verified copy")
        XCTAssertEqual(store.refresh().first?.status, .waiting)
        let result = Receiver(transport: t, destination: { dest }).scan()
        XCTAssertEqual(result.received.count, 1)
        XCTAssertNotNil(t.readReceipt(for: rec.inboxName))
        XCTAssertEqual(store.refresh().first?.status, .delivered)
        XCTAssertEqual(try Data(contentsOf: dest.appendingPathComponent("Photo.heic")), Data("pic".utf8))
    }

    // Rule: never overwrite. A file already in the destination stays; the new one gets " 2".
    func testNeverOverwrite() throws {
        let root = tempRoot(), dest = tempRoot()
        let t = FolderTransport(root: root, isICloud: false)
        try Data("old".utf8).write(to: dest.appendingPathComponent("A.txt"))
        let src = tempRoot().appendingPathComponent("A.txt")
        try Data("new".utf8).write(to: src)
        _ = try Sender.send(file: src, transport: t, store: SentStore(transport: t), removeSourceAfter: false)
        let result = Receiver(transport: t, destination: { dest }).scan()
        XCTAssertEqual(result.received.first?.url.lastPathComponent, "A 2.txt")
        XCTAssertEqual(try String(contentsOf: dest.appendingPathComponent("A.txt")), "old")
        XCTAssertEqual(try String(contentsOf: dest.appendingPathComponent("A 2.txt")), "new")
    }
}

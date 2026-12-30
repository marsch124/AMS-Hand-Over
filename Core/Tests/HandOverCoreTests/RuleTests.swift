import XCTest
@testable import HandOverCore

final class RuleTests: XCTestCase {
    private func tempRoot() -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("handover-test-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    // Rule: an item from the Mac is new until its name is in the seen set.
    func testNewFromMac() {
        XCTAssertEqual(NewFromMac.unseen(current: ["a.pdf", "b.png"], seen: ["a.pdf", "old.txt"]), ["b.png"])
        XCTAssertTrue(NewFromMac.unseen(current: [], seen: ["a.pdf"]).isEmpty)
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
        XCTAssertEqual(try Data(contentsOf: dest.appendingPathComponent(DayFolder.name(for: Date())).appendingPathComponent("Photo.heic")), Data("pic".utf8))
    }

    // Rule: never overwrite. A file already in the destination stays; the new one gets " 2".
    func testNeverOverwrite() throws {
        let root = tempRoot(), dest = tempRoot()
        let t = FolderTransport(root: root, isICloud: false)
        let day = dest.appendingPathComponent(DayFolder.name(for: Date()))
        try FileManager.default.createDirectory(at: day, withIntermediateDirectories: true)
        try Data("old".utf8).write(to: day.appendingPathComponent("A.txt"))
        let src = tempRoot().appendingPathComponent("A.txt")
        try Data("new".utf8).write(to: src)
        _ = try Sender.send(file: src, transport: t, store: SentStore(transport: t), removeSourceAfter: false)
        let result = Receiver(transport: t, destination: { dest }).scan()
        XCTAssertEqual(result.received.first?.url?.lastPathComponent, "A 2.txt")
        XCTAssertEqual(try String(contentsOf: day.appendingPathComponent("A.txt")), "old")
        XCTAssertEqual(try String(contentsOf: day.appendingPathComponent("A 2.txt")), "new")
    }

    // 0.2 rule: one folder per day, yyyy-MM-dd.
    func testDayFolderName() {
        let utc = TimeZone(identifier: "UTC")!
        XCTAssertEqual(DayFolder.name(for: Date(timeIntervalSince1970: 1_796_501_730), timeZone: utc), "2026-12-05")
    }

    // 0.2 rule: a screenshot is renamed by date; the phone's flag or a "Screenshot" name makes it one; other files are not.
    func testScreenshotRename() {
        let utc = TimeZone(identifier: "UTC")!
        XCTAssertEqual(ScreenshotName.renamed(date: Date(timeIntervalSince1970: 1_796_501_730), ext: "PNG", timeZone: utc), "Screenshot 2026-12-05 20.15.30.png")
        XCTAssertTrue(ScreenshotName.isScreenshot(name: "IMG_1.PNG", kind: .screenshot))
        XCTAssertTrue(ScreenshotName.isScreenshot(name: "Screenshot 5.png", kind: nil))
        XCTAssertFalse(ScreenshotName.isScreenshot(name: "IMG_1.HEIC", kind: .file))
    }

    // 0.2 rule: text and links go to the clipboard (and the inbox file is removed at once); a screenshot is renamed in the day folder.
    func testClipboardTextRouting() throws {
        XCTAssertEqual(ItemRouting.route(for: .text), .clipboard)
        XCTAssertEqual(ItemRouting.route(for: .link), .clipboard)
        XCTAssertEqual(ItemRouting.route(for: .file), .folder)
        XCTAssertEqual(ItemRouting.route(for: .screenshot), .folder)
        let root = tempRoot(), dest = tempRoot()
        let t = FolderTransport(root: root, isICloud: false)
        let store = SentStore(transport: t)
        let txt = tempRoot().appendingPathComponent("Text.txt")
        try Data("hello".utf8).write(to: txt)
        let shot = tempRoot().appendingPathComponent("IMG_9.PNG")
        try Data("png".utf8).write(to: shot)
        _ = try Sender.send(file: txt, transport: t, store: store, kind: .text, removeSourceAfter: false)
        _ = try Sender.send(file: shot, transport: t, store: store, kind: .screenshot, removeSourceAfter: false)
        var clip: [String] = []
        let result = Receiver(transport: t, destination: { dest }, textSink: { clip.append($0) }).scan()
        XCTAssertEqual(clip, ["hello"])
        XCTAssertEqual(result.received.count, 2)
        XCTAssertFalse(FileManager.default.fileExists(atPath: t.inbox.appendingPathComponent("Text.txt").path), "inbox file removed at once")
        let day = dest.appendingPathComponent(DayFolder.name(for: Date()))
        let names = try FileManager.default.contentsOfDirectory(atPath: day.path)
        XCTAssertEqual(names.count, 1)
        XCTAssertTrue(names[0].hasPrefix("Screenshot ") && names[0].hasSuffix(".png"))
    }

    // 0.2 rule: a failed send is retried 3 times (4 tries in all), then the error comes through; a success on the way stops it.
    func testRetryCount() {
        struct Boom: Error {}
        var calls = 0
        XCTAssertThrowsError(try RetryPolicy.run(sleep: { _ in }) { calls += 1; throw Boom() })
        XCTAssertEqual(calls, 4)
        calls = 0
        XCTAssertEqual(try RetryPolicy.run(sleep: { _ in }) { () -> Int in calls += 1; if calls < 3 { throw Boom() }; return 7 }, 7)
        XCTAssertEqual(calls, 3)
    }

    // 0.2 rule: over 100 MB the phone asks before sending.
    func testBigFileWarning() {
        XCTAssertFalse(BigFile.needsWarning(size: 100_000_000))
        XCTAssertTrue(BigFile.needsWarning(size: 100_000_001))
    }

    // 0.2 rule: "Mac last seen 2 min ago" from the heartbeat; the Sent list clears after 30 days.
    func testHeartbeatText() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertEqual(Heartbeat.text(lastSeen: now.addingTimeInterval(-130), now: now), "Mac last seen 2 min ago")
        XCTAssertEqual(Heartbeat.text(lastSeen: now.addingTimeInterval(-20), now: now), "Mac last seen just now")
        XCTAssertEqual(Heartbeat.text(lastSeen: now.addingTimeInterval(-7300), now: now), "Mac last seen 2 h ago")
        XCTAssertEqual(Heartbeat.text(lastSeen: nil, now: now), "Mac not seen yet")
        XCTAssertTrue(Heartbeat.isFresh(lastSeen: now.addingTimeInterval(-100), now: now))
        XCTAssertFalse(Heartbeat.isFresh(lastSeen: now.addingTimeInterval(-200), now: now))
        XCTAssertFalse(History.isExpired(now.addingTimeInterval(-29 * 86400), now: now))
        XCTAssertTrue(History.isExpired(now.addingTimeInterval(-31 * 86400), now: now))
    }

    // 0.3 rule: files the Mac sends as "ToPhotos-<name>" go to the iPhone Photos library and show without the prefix.
    func testToPhotosPrefix() {
        XCTAssertTrue(ToPhotos.hasPrefix("ToPhotos-Beach.png"))
        XCTAssertEqual(ToPhotos.stripped("ToPhotos-Beach.png"), "Beach.png")
        XCTAssertEqual(ToPhotos.stripped("Beach.png"), "Beach.png")
        XCTAssertFalse(ToPhotos.hasPrefix("ToPhotos-"))
    }

    // 0.12 rule: a file from the Mac leaves iCloud only once every device seen in 30 days has taken it.
    func testOutboxShare() {
        let now = Date()
        let devices = ["phone": now, "ipad": now.addingTimeInterval(-86400), "old": now.addingTimeInterval(-40 * 86400)]
        XCTAssertFalse(OutboxShare.canRemove(size: 10, taken: ["phone": 10], devices: devices, now: now))
        XCTAssertTrue(OutboxShare.canRemove(size: 10, taken: ["phone": 10, "ipad": 10], devices: devices, now: now))
        XCTAssertFalse(OutboxShare.canRemove(size: 10, taken: ["phone": 10, "ipad": 7], devices: devices, now: now))
        XCTAssertFalse(OutboxShare.canRemove(size: 10, taken: [:], devices: [:], now: now))
        XCTAssertTrue(OutboxShare.isMark(OutboxShare.markName(for: "a.png", device: "phone")))
        XCTAssertEqual(InboxRules.readiness(InboxEntry(name: "a.png.taken-phone", url: URL(fileURLWithPath: "/x"), isPlaceholder: false, isDownloaded: true)), .ignore)
    }

    // 0.13 rule: a Sent entry says which device sent it; old entries (no device) came from the iPhone.
    func testSentFrom() throws {
        let old = #"{"id":"6F1D2C3B-0000-4000-8000-000000000001","name":"a.png","inboxName":"a.png","size":1,"sentAt":"2026-12-01T10:00:00Z","status":"waiting"}"#
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        let r = try dec.decode(SentRecord.self, from: Data(old.utf8))
        XCTAssertEqual(r.fromShown, "iPhone")
        var n = r; n.from = "iPad"
        XCTAssertEqual(n.fromShown, "iPad")
    }

    // 0.15 rule: iPhone and iPad send to each other through "To iPad" / "To iPhone"; a send says where it went.
    func testDeviceChannel() {
        XCTAssertEqual(DeviceKind.other(of: "iPhone"), "iPad")
        XCTAssertEqual(DeviceKind.other(of: "iPad"), "iPhone")
        XCTAssertEqual(DeviceChannel.folderName(for: "iPad"), "To iPad")
        XCTAssertEqual(Heartbeat.text(lastSeen: nil, now: Date(), name: "iPad"), "iPad not seen yet")
        var r = SentRecord(id: UUID(), name: "a", inboxName: "a", size: 1, sentAt: Date(), status: .waiting)
        XCTAssertEqual(r.toShown, "Mac")
        r.to = "iPad"
        XCTAssertEqual(r.toShown, "iPad")
    }

    // 0.21 rule: the Share sheet remembers Mac or the other device; marking is offered for 1 to 10 pictures; the note names the target.
    func testShareRule() {
        XCTAssertEqual(ShareRule.target(stored: "iPad", device: "iPhone"), "iPad")
        XCTAssertEqual(ShareRule.target(stored: "iPad", device: "iPad"), "Mac")
        XCTAssertNil(ShareRule.recordTo("Mac"))
        XCTAssertEqual(ShareRule.recordTo("iPhone"), "iPhone")
        XCTAssertTrue(ShareRule.offersMark(pictures: 10, shared: 10))
        XCTAssertFalse(ShareRule.offersMark(pictures: 11, shared: 11))
        XCTAssertFalse(ShareRule.offersMark(pictures: 2, shared: 3))
        XCTAssertEqual(ShareRule.sendingNote("iPad"), "Sending to iPad…")
        XCTAssertEqual(ShareRule.doneNote(sent: 2, of: 3, target: "Mac"), "Handed over 2 of 3 to Mac")
        XCTAssertEqual(ShareRule.doneNote(sent: 1, of: 1, target: "iPad"), "Handed over to iPad")
        // 0.37: the Mark screen of the Share sheet has one button per place, the other device first, then the Mac.
        XCTAssertEqual(ShareRule.sendTargets(device: "iPhone"), ["iPad", "Mac"])
        XCTAssertEqual(ShareRule.sendTargets(device: "iPad"), ["iPhone", "Mac"])
        XCTAssertEqual(ShareRule.symbol("Mac"), "desktopcomputer")
        XCTAssertEqual(ShareRule.symbol("iPad"), "ipad")
    }
}

final class Release021Tests: XCTestCase {
    // Rule: only pictures go onto the clipboard; the clipboard names follow the screenshot pattern.
    func testPictureAndClipboardNames() {
        for n in ["a.PNG", "b.jpg", "c.jpeg", "d.heic", "e.gif", "f.tiff"] { XCTAssertTrue(PictureItem.isPicture(name: n), n) }
        for n in ["a.pdf", "b.txt", "png", "c.mov"] { XCTAssertFalse(PictureItem.isPicture(name: n), n) }
        let tz = TimeZone(identifier: "UTC")!
        let d = Date(timeIntervalSince1970: 1_796_500_000)
        XCTAssertTrue(ClipboardName.picture(date: d, timeZone: tz).hasPrefix("Screenshot 20"))
        XCTAssertTrue(ClipboardName.text(date: d, timeZone: tz).hasPrefix("Text 20"))
        XCTAssertTrue(ClipboardName.text(date: d, timeZone: tz).hasSuffix(".txt"))
    }

    // Rule: only exact yyyy-MM-dd folders strictly older than 30 days go to the Bin.
    func testDayFolderCleanup() {
        let tz = TimeZone(identifier: "UTC")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let today = cal.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 12))!
        let names = ["2026-11-08", "2026-11-07", "2026-12-05", "2026-11-8", "2026-13-01", "2026-11-07 old", "Archive", "2026-11-07.zip", "2027-01-01"]
        XCTAssertEqual(DayFolderCleanup.toMove(names: names, today: today, timeZone: tz), ["2026-11-07"])
    }

    // Rule: the Bin clean-up runs only in a folder named "Hand Over".
    func testDayFolderCleanupOnlyInHandOverFolder() {
        XCTAssertTrue(DayFolderCleanup.mayRun(inFolderNamed: "Hand Over"))
        XCTAssertFalse(DayFolderCleanup.mayRun(inFolderNamed: "Downloads"))
        XCTAssertFalse(DayFolderCleanup.mayRun(inFolderNamed: "Hand Over 2"))
    }

    // Rule: a kept copy counts its 7 days from the moment it was made, not from the source file's old date.
    func testSentCopyGetsNewDate() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("sc-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }
        let src = dir.appendingPathComponent("old.png")
        try Data("x".utf8).write(to: src)
        let old = Date().addingTimeInterval(-30 * 86400)
        try fm.setAttributes([.creationDate: old, .modificationDate: old], ofItemAtPath: src.path)
        let r = SentRecord(id: UUID(), name: "old.png", inboxName: "old.png", size: 1, sentAt: Date(), status: .waiting, savedAs: nil, deliveredAt: nil, kind: .file, from: "iPhone", to: nil)
        let copies = dir.appendingPathComponent("copies")
        SentCopies.keep(src, for: r, in: copies)
        SentCopies.cleanUp(in: copies)
        XCTAssertTrue(fm.fileExists(atPath: SentCopies.url(in: copies, for: r).path))
    }

    // Rule: a copy is cleared after 7 days; a row may be sent again only with a copy and from this device.
    func testSentCopies() {
        let now = Date()
        XCTAssertFalse(SentCopies.isExpired(now.addingTimeInterval(-6 * 86400), now: now))
        XCTAssertTrue(SentCopies.isExpired(now.addingTimeInterval(-8 * 86400), now: now))
        var r = SentRecord(id: UUID(), name: "a.png", inboxName: "a.png", size: 5, sentAt: now, status: .waiting, savedAs: nil, deliveredAt: nil, kind: .file, from: "iPhone", to: nil)
        XCTAssertTrue(SentCopies.canSendAgain(r, copyExists: true, device: "iPhone"))
        XCTAssertFalse(SentCopies.canSendAgain(r, copyExists: false, device: "iPhone"))
        r.from = "iPad"
        XCTAssertFalse(SentCopies.canSendAgain(r, copyExists: true, device: "iPhone"))
        XCTAssertFalse(SentCopies.shouldKeep(size: 100_000_001))
    }

    // Rule: a notice lists only real names not announced before; message reads "From your Mac: ...".
    func testArrivalNotice() {
        let n = ArrivalNotice.newNames(current: ["b.pdf", "a.png", ".hidden", "a.png.receipt", "a.png.handover-meta", "b.pdf.taken-X", "old.txt"], announced: ["old.txt"])
        XCTAssertEqual(n, ["a.png", "b.pdf"])
        XCTAssertEqual(ArrivalNotice.message(groups: [("Mac", n)]), "From your Mac: 2 new things")
        XCTAssertEqual(ArrivalNotice.message(groups: [("Mac", ["Report.pdf"]), ("iPad", [])]), "From your Mac: Report.pdf")
        XCTAssertNil(ArrivalNotice.message(groups: [("Mac", [])]))
    }

    /// 0.22: writes into the shared folder go through coordination (tells iCloud at once); move refuses a taken name.
    func testCoordinatedFilesAndUploadNote() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("coord-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let a = root.appendingPathComponent("a.txt"), b = root.appendingPathComponent("b.txt")
        try CoordinatedFiles.write(Data("hi".utf8), to: a)
        XCTAssertEqual(try String(contentsOf: a, encoding: .utf8), "hi")
        try CoordinatedFiles.move(a, to: b)
        XCTAssertFalse(FileManager.default.fileExists(atPath: a.path))
        try CoordinatedFiles.write(Data("x".utf8), to: a)
        XCTAssertThrowsError(try CoordinatedFiles.move(a, to: b))
        CoordinatedFiles.remove(b)
        XCTAssertFalse(FileManager.default.fileExists(atPath: b.path))
        XCTAssertFalse(CoordinatedFiles.isUploaded(a))   // not an iCloud file: never reported as in iCloud
        // Sending leaves no half-written file in the inbox.
        let t = FolderTransport(root: root.appendingPathComponent("T"), isICloud: false)
        try t.prepare()
        let name = try t.put(from: a, name: "a.txt", kind: .file, progress: nil)
        let left = try FileManager.default.contentsOfDirectory(atPath: t.inbox.path)
        XCTAssertTrue(left.contains(name))
        XCTAssertFalse(left.contains { $0.hasPrefix(".partial-") })
        XCTAssertTrue(UploadNote.line(uploaded: true, target: "Mac").contains("in iCloud now"))
        XCTAssertTrue(UploadNote.line(uploaded: false, target: "iPad").contains("the iPad"))
        XCTAssertTrue(UploadNote.line(uploaded: true, target: "iPad and Mac").contains("the iPad and the Mac take it"))
    }

    /// 0.50: what is said about the connection is measured; a file already in iCloud never gets it.
    func testICloudPauseIsMeasured() {
        XCTAssertNil(ICloudPause.from(connected: true, answers: true, stuck: false))
        XCTAssertEqual(ICloudPause.from(connected: true, answers: false, stuck: true), .offline)
        XCTAssertEqual(ICloudPause.from(connected: false, answers: true, stuck: false), .offline)
        XCTAssertEqual(ICloudPause.from(connected: true, answers: true, stuck: true), .stuck)
        let now = Date()
        XCTAssertFalse(ICloudPause.phoneStuck(waitingSince: nil, now: now))
        XCTAssertFalse(ICloudPause.phoneStuck(waitingSince: now.addingTimeInterval(-20), now: now))
        XCTAssertTrue(ICloudPause.phoneStuck(waitingSince: now.addingTimeInterval(-61), now: now))
        XCTAssertEqual(UploadNote.wait(nil), 20)
        XCTAssertEqual(UploadNote.wait(.offline), 3)
        XCTAssertEqual(ShareRule.doneNote(sent: 1, of: 1, target: "Mac", waiting: true), "Waiting to go to Mac")
        XCTAssertTrue(UploadNote.line(uploaded: false, target: "Mac", pause: .offline).contains("no internet"))
        XCTAssertTrue(UploadNote.line(uploaded: false, target: "Mac").contains("opening Hand Over"))
        XCTAssertTrue(UploadNote.line(uploaded: true, target: "Mac", pause: .offline).contains("in iCloud now"))
        XCTAssertTrue(Heartbeat.away(name: "Mac").contains("unable to reach iCloud"))
    }

    /// 0.51: each tool keeps its own colour and thickness; the crop frame stays inside the picture; text scales smoothly.
    func testMarkToolsRememberAndCropFrameStaysInside() {
        let d = UserDefaults(suiteName: "handover.test.\(UUID().uuidString)")!
        XCTAssertEqual(MarkMemory.value(MarkMemory.colourKey("pen"), fallback: 5, range: 0...6, in: d), 5)
        d.set(2, forKey: MarkMemory.colourKey("pen"))
        d.set(9, forKey: MarkMemory.sizeKey("pen"))
        XCTAssertEqual(MarkMemory.value(MarkMemory.colourKey("pen"), fallback: 5, range: 0...6, in: d), 2)
        XCTAssertEqual(MarkMemory.value(MarkMemory.colourKey("line"), fallback: 4, range: 0...6, in: d), 4)
        XCTAssertEqual(MarkMemory.value(MarkMemory.sizeKey("pen"), fallback: 1, range: 0...2, in: d), 1)

        let frame = CGRect(x: 100, y: 100, width: 200, height: 300)
        XCTAssertEqual(CropRule.grip(at: CGPoint(x: 105, y: 95), frame: frame, reach: 30), CropRule.Grip(left: true, top: true))
        XCTAssertEqual(CropRule.grip(at: CGPoint(x: 295, y: 250), frame: frame, reach: 30), CropRule.Grip(right: true))
        XCTAssertEqual(CropRule.grip(at: CGPoint(x: 200, y: 250), frame: frame, reach: 30)?.isMove, true)
        XCTAssertNil(CropRule.grip(at: CGPoint(x: 400, y: 250), frame: frame, reach: 30))
        // A small frame keeps a middle to move it by; a frame smaller than the least size is not made bigger.
        let small = CGRect(x: 100, y: 100, width: 48, height: 48)
        XCTAssertEqual(CropRule.grip(at: CGPoint(x: 124, y: 124), frame: small, reach: 28)?.isMove, true)
        XCTAssertEqual(CropRule.grip(at: CGPoint(x: 104, y: 124), frame: small, reach: 28), CropRule.Grip(left: true))
        let tiny = CGRect(x: 0.4, y: 0.4, width: 0.05, height: 0.05)
        XCTAssertEqual(CropRule.resized(tiny, grip: CropRule.Grip(right: true), by: CGPoint(x: -1, y: 0), minSize: CGSize(width: 0.2, height: 0.2)).width, 0.05, accuracy: 0.0001)

        let m = CGSize(width: 0.1, height: 0.1)
        let pulled = CropRule.resized(CropRule.whole, grip: CropRule.Grip(left: true, top: true), by: CGPoint(x: 0.2, y: 0.3), minSize: m)
        XCTAssertEqual(pulled.minX, 0.2, accuracy: 0.0001); XCTAssertEqual(pulled.minY, 0.3, accuracy: 0.0001)
        XCTAssertEqual(pulled.maxX, 1, accuracy: 0.0001); XCTAssertEqual(pulled.maxY, 1, accuracy: 0.0001)
        let tooFar = CropRule.resized(pulled, grip: CropRule.Grip(right: true), by: CGPoint(x: -5, y: 0), minSize: m)
        XCTAssertEqual(tooFar.width, 0.1, accuracy: 0.0001)
        let outside = CropRule.resized(pulled, grip: CropRule.Grip(left: true, bottom: true), by: CGPoint(x: -5, y: 5), minSize: m)
        XCTAssertEqual(outside.minX, 0, accuracy: 0.0001); XCTAssertEqual(outside.maxY, 1, accuracy: 0.0001)
        let moved = CropRule.moved(CGRect(x: 0.2, y: 0.2, width: 0.5, height: 0.5), by: CGPoint(x: 2, y: -2))
        XCTAssertEqual(moved.minX, 0.5, accuracy: 0.0001); XCTAssertEqual(moved.minY, 0, accuracy: 0.0001)
        XCTAssertTrue(CropRule.isWhole(CropRule.whole)); XCTAssertFalse(CropRule.isWhole(pulled))

        XCTAssertEqual(TextScaleRule.scaled(0.048, from: 100, to: 150), 0.072, accuracy: 0.0001)
        XCTAssertEqual(TextScaleRule.scaled(0.048, from: 100, to: 1), TextScaleRule.smallest)
        XCTAssertEqual(TextScaleRule.scaled(0.048, from: 100, to: 100_000), TextScaleRule.largest)
    }

    /// 0.53: resting at the end of a new arrow makes it straight: what counts as resting, and as an arrow.
    func testHoldAtTheEndOfAnArrow() {
        XCTAssertEqual(HoldRule.seconds, 0.5)
        XCTAssertFalse(HoldRule.moved(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 104, y: 103)))
        XCTAssertTrue(HoldRule.moved(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 107, y: 100)))
        XCTAssertFalse(HoldRule.longEnough(CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 10)))
        XCTAssertTrue(HoldRule.longEnough(CGPoint(x: 0, y: 0), CGPoint(x: 24, y: 0)))
        XCTAssertFalse(HoldRule.movedOn(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 115, y: 100)))
        XCTAssertTrue(HoldRule.movedOn(from: CGPoint(x: 100, y: 100), to: CGPoint(x: 121, y: 100)))
    }

    /// 0.52: the note's band under the picture: words sized by the width, a least width, a clean and bounded note.
    func testNoteBandSizesAndCleanNote() {
        XCTAssertEqual(NoteBandRule.fontSize(width: 1179), 42)
        XCTAssertEqual(NoteBandRule.fontSize(width: 300), 20)
        XCTAssertEqual(NoteBandRule.fontSize(width: 4000), 96)
        XCTAssertEqual(NoteBandRule.pad(fontSize: 42), 34)
        XCTAssertEqual(NoteBandRule.canvasWidth(pictureWidth: 200), 480)
        XCTAssertEqual(NoteBandRule.canvasWidth(pictureWidth: 1179), 1179)
        XCTAssertEqual(NoteBandRule.clean("  Why 161.30?\n\n "), "Why 161.30?")
        XCTAssertEqual(NoteBandRule.clean(" \n "), "")
        XCTAssertEqual(NoteBandRule.clean(String(repeating: "a", count: 5000)).count, 2000)
        XCTAssertEqual(NoteBandRule.clean("one\n\n\n\n  \ntwo"), "one\n\ntwo")
        let many = NoteBandRule.clean((1...100).map { "l\($0)" }.joined(separator: "\n"))
        XCTAssertEqual(many.components(separatedBy: "\n").count, 60)
        XCTAssertTrue(many.hasSuffix("l99 l100"))
        XCTAssertEqual(NoteBandRule.clean("one\r\ntwo\rthree"), "one\ntwo\nthree")
        let full = NoteBandRule.clean(String(repeating: "ab\r\n", count: 900))
        XCTAssertLessThanOrEqual(full.count, 2000)
        XCTAssertEqual(NoteBandRule.clean(full), full)
    }

    /// 0.54: files landing together ring once; a later one rings again; a clock set back never silences it.
    func testArrivalRingsOncePerBurst() {
        let t = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertTrue(ArrivalRing.mayStart(last: nil, now: t, length: 2.2))
        XCTAssertFalse(ArrivalRing.mayStart(last: t, now: t.addingTimeInterval(1), length: 2.2))
        XCTAssertTrue(ArrivalRing.mayStart(last: t, now: t.addingTimeInterval(3), length: 2.2))
        XCTAssertTrue(ArrivalRing.mayStart(last: t, now: t.addingTimeInterval(-60), length: 2.2))
    }

    /// 0.55: settings from before keep Hero twice; a choice survives saving; an unknown sound reads as Hero, the rest stays.
    func testArrivalSoundChoiceIsKept() throws {
        func read(_ j: String) throws -> MacSettings { try JSONDecoder().decode(MacSettings.self, from: Data(j.utf8)) }
        let old = try read(#"{"openAtLogin":true,"soundOnArrival":false}"#)
        XCTAssertEqual(old.arrivalSound, .hero); XCTAssertTrue(old.arrivalTwice); XCTAssertFalse(old.soundOnArrival)
        let mine = MacSettings(arrivalSound: .funk, arrivalTwice: false)
        XCTAssertEqual(try JSONDecoder().decode(MacSettings.self, from: JSONEncoder().encode(mine)), mine)
        let odd = try read(#"{"arrivalSound":"Gong","arrivalTwice":false,"binOldFolders":true}"#)
        XCTAssertEqual(odd.arrivalSound, .hero); XCTAssertFalse(odd.arrivalTwice); XCTAssertTrue(odd.binOldFolders)
    }

    /// 0.57: older settings keep their sound; the words survive saving; an empty field still says something; the voice fits the words.
    func testArrivalWords() throws {
        let old = try JSONDecoder().decode(MacSettings.self, from: Data(#"{"arrivalSound":"Submarine","arrivalTwice":true}"#.utf8))
        XCTAssertFalse(old.arrivalSpeaks); XCTAssertEqual(old.arrivalSound, .submarine)
        let mine = MacSettings(arrivalSound: .glass, arrivalSpeaks: true, arrivalWords: "Picture is here")
        XCTAssertEqual(try JSONDecoder().decode(MacSettings.self, from: JSONEncoder().encode(mine)), mine)
        XCTAssertEqual(ArrivalWords.said(" \n ", .file), ArrivalKind.file.standard)
        XCTAssertEqual(ArrivalWords.said(" Picture\n is  here ", .picture), "Picture is here")
        XCTAssertEqual(ArrivalWords.said(String(repeating: "a", count: 500), .link).count, ArrivalWords.limit)
        XCTAssertEqual(ArrivalWords.language("Your screenshot is ready"), "en")
        XCTAssertEqual(ArrivalWords.language("Das Bild ist angekommen"), "de")
        XCTAssertEqual(ArrivalWords.language("Nu har bilden kommit fram"), "sv")
    }

    /// 0.58: the one text of 0.57 stays the text for all; each kind keeps its own; a mixed arrival names each kind once, in order.
    func testArrivalTextPerKind() throws {
        let old = try JSONDecoder().decode(MacSettings.self, from: Data(#"{"arrivalSpeaks":true,"arrivalWords":"Look here","arrivalPace":"Wild"}"#.utf8))
        for k in ArrivalKind.allCases { XCTAssertEqual(old.words(k), "Look here") }
        XCTAssertNil(old.arrivalVoice); XCTAssertEqual(old.arrivalPace, .normal)
        let mine = MacSettings(arrivalSpeaks: true, arrivalWords: "Picture", arrivalWordsFile: "", arrivalWordsLink: "Link", arrivalVoice: "some.voice", arrivalPace: .slow)
        XCTAssertEqual(try JSONDecoder().decode(MacSettings.self, from: JSONEncoder().encode(mine)), mine)
        let pdf = Received(name: "Report.pdf"), photo = Received(name: "Photo.HEIC"), shot = Received(name: "x", kind: .screenshot)
        let link = Received(name: "l", kind: .link), text = Received(name: "t", kind: .text)
        XCTAssertEqual(ArrivalKind.of([pdf]), [.file]); XCTAssertEqual(ArrivalKind.of([photo, shot]), [.picture]); XCTAssertEqual(ArrivalKind.of([shot]), [.picture])
        XCTAssertEqual(ArrivalKind.of([link]), [.link]); XCTAssertEqual(ArrivalKind.of([text]), [.link])
        XCTAssertEqual(ArrivalKind.of([link, pdf]), [.file, .link]); XCTAssertEqual(ArrivalKind.of([link, pdf, photo]), [.picture, .file, .link])
    }

    /// 0.56: the folder line in Settings: short words, and the real path without the sandbox container.
    func testFolderWords() {
        let boxed = "/Users/anna/Library/Containers/com.example.App/Data/Downloads/Hand Over"
        XCTAssertEqual(FolderWords.real(boxed), "/Users/anna/Downloads/Hand Over")
        XCTAssertEqual(FolderWords.short(boxed), "Downloads \u{203A} Hand Over")
        XCTAssertEqual(FolderWords.short("/Users/anna/Library/Mobile Documents/com~apple~CloudDocs/Inbox"), "iCloud Drive \u{203A} Inbox")
        XCTAssertEqual(FolderWords.short("/Users/anna/Library/Mobile Documents/iCloud~md~obsidian/Documents/Notes"), "iCloud Drive \u{203A} Obsidian \u{203A} Notes")
        XCTAssertEqual(FolderWords.short("/Users/anna/Library/CloudStorage/GoogleDrive-a@example.com/Files"), "GoogleDrive \u{203A} Files")
        XCTAssertEqual(FolderWords.real("/Users/anna/Library/Containers/com.other/Data/Documents"), "/Users/anna/Library/Containers/com.other/Data/Documents")
        XCTAssertTrue(FolderWords.inBin("/Users/anna/.Trash/Hand Over")); XCTAssertFalse(FolderWords.inBin(boxed))
        XCTAssertEqual(FolderWords.short("/Volumes/Backup Disk/Files"), "Backup Disk \u{203A} Files")
        XCTAssertEqual(FolderWords.short("/Users/Shared/Files"), "Shared \u{203A} Files")
        XCTAssertEqual(FolderWords.short("/Users/anna"), "anna")
        XCTAssertEqual(FolderWords.short("/"), "/")
    }
}

import SwiftUI
import PhotosUI
import Photos
import UniformTypeIdentifiers
import HandOverCore

/// A photo or video from the picker, copied to a temporary file (the original, not a re-saved copy).
struct PickedFile: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .item) { received in
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("handover-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let dest = dir.appendingPathComponent(received.file.lastPathComponent)
            try FileManager.default.copyItem(at: received.file, to: dest)
            return PickedFile(url: dest)
        }
    }
}

struct Outgoing: Identifiable {
    let id = UUID()
    var url: URL
    var kind: ItemKind
    var size: Int64
    var removeAfter: Bool
    /// The name to show on the other side (a kept copy is named by its id); nil = the file's own name.
    var name: String? = nil
    /// Where it goes; nil = the chosen target.
    var dest: String? = nil
}

/// A file the Mac sent to the phone, now kept in the app.
struct FromMacItem: Identifiable, Equatable {
    /// Files from the Mac keep their plain name as id (seen-list of 0.11); others carry their source.
    var id: String { source == "Mac" ? url.lastPathComponent : "\(source)/\(url.lastPathComponent)" }
    var source = "Mac"
    let url: URL
    let size: Int64
    let date: Date
    var savedToPhotos = false
    /// The name without the "ToPhotos-" prefix.
    var displayName: String { ToPhotos.stripped(url.lastPathComponent) }
}

@MainActor
final class PhoneModel: ObservableObject {
    @Published var records: [SentRecord] = []
    /// One red line; its own id keeps two failures with the same words apart (each has its own Try again).
    struct Problem: Identifiable, Equatable { let id = UUID(); let text: String; init(_ text: String) { self.text = text } }
    @Published var problems: [Problem] = []
    @Published var busy = false
    /// While sending: 0...1 over everything in this round, and what is being sent.
    @Published var progress: Double?
    @Published var sendingName = ""
    @Published var macText = "Mac not seen yet"
    @Published var macFresh = false
    @Published var fromMac: [FromMacItem] = []
    /// From the other device of the pair (iPhone or iPad), 0.15.
    @Published var fromOther: [FromMacItem] = []
    /// Where the next file goes: "Mac" or the other device ("iPad" on the iPhone, "iPhone" on the iPad). Remembered.
    @Published var target: String = {
        let t = UserDefaults.standard.string(forKey: "handover.target") ?? "Mac"
        return t == DeviceKind.other(of: DeviceKind.current) ? t : "Mac"
    }()
    /// The other device of the pair.
    var other: String { DeviceKind.other(of: DeviceKind.current) }
    /// Channels: the folder this device sends to (other) and the one it takes from (mine).
    private var refreshing = false
    private var toOther: FolderTransport?
    private var mine: FolderTransport?
    @Published var shots: [ShotThumb] = []
    @Published var shotsDenied = false
    @Published var markSource: MarkSource?
    /// Files over 100 MB wait here for Send or Cancel.
    @Published var bigPending: [Outgoing]?
    /// A failed send keeps its file; the red line gets "Try again" (key = the line's text).
    @Published var retry: [UUID: Outgoing] = [:]
    /// Ids of Sent records whose copy is still here (0.21).
    @Published var copies: Set<UUID> = []
    private var transport: FolderTransport?
    private var store: SentStore?
    private var savingToPhotos = false
    private static let savedKey = "handover.savedToPhotos"
    private static let seenKey = "handover.seenFromMac"
    /// Names of things from the Mac that are listed but not yet seen. Empty = nothing new.
    @Published var newNames: Set<String> = []
    private var savedNames: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: Self.savedKey) ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: Self.savedKey) }
    }

    /// Dev builds (no iCloud entitlement) use a local folder inside the app; production uses iCloud.
    private var fallbackLocal: URL? {
        #if HANDOVER_LOCAL
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("HandOverLocal")
        #else
        return nil
        #endif
    }

    /// This device's own id for the Mac's outbox (one per install, kept).
    static var deviceID: String {
        let d = UserDefaults.standard
        if let id = d.string(forKey: "handover.deviceID") { return id }
        let id = UUID().uuidString
        d.set(id, forKey: "handover.deviceID")
        return id
    }

    /// Copies of what was sent, 7 days, for the small pictures and "Send again" (Caches may be emptied by the system; then the button is simply gone).
    nonisolated static var copiesDir: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("Sent copies", isDirectory: true)
    }
    func copyURL(_ r: SentRecord) -> URL? {
        let u = SentCopies.url(in: Self.copiesDir, for: r)
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }
    func canSendAgain(_ r: SentRecord) -> Bool {
        SentCopies.canSendAgain(r, copyExists: copyURL(r) != nil, device: DeviceKind.current)
    }
    /// Sends the kept copy again, to where it went the first time.
    func sendAgain(_ r: SentRecord) {
        guard canSendAgain(r), let u = copyURL(r) else { return }
        var o = outgoing(u, kind: r.kind ?? .file, removeAfter: false)
        o.name = r.name
        o.dest = r.toShown
        submit([o])
    }
    func tryAgain(_ line: Problem) {
        guard let o = retry[line.id] else { return }
        retry[line.id] = nil
        problems.removeAll { $0.id == line.id }
        submit([o])
    }
    /// Dismiss: the red lines go, and so do the files kept for "Try again".
    func dismissProblems() {
        for o in retry.values where o.removeAfter { try? FileManager.default.removeItem(at: o.url.deletingLastPathComponent()) }
        retry = [:]
        problems = []
    }

    private var fromMacDir: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("From Mac", isDirectory: true)
    }

    func ready() async -> Bool {
        if transport != nil { return true }
        do {
            let t = try await TransportFactory.make(fallbackLocal: fallbackLocal)
            transport = t
            SentCopies.cleanUp(in: Self.copiesDir)
            let s = SentStore(transport: t)
            let me = DeviceKind.current, them = DeviceKind.other(of: me)
            let a = DeviceChannel.transport(root: t.root, isICloud: t.isICloud, to: them)
            let b = DeviceChannel.transport(root: t.root, isICloud: t.isICloud, to: me)
            toOther = a; mine = b
            s.channels = [them: a, me: b]
            store = s
            return true
        } catch {
            problems = [Problem(error.localizedDescription)]
            return false
        }
    }

    // MARK: Refresh

    func refresh() async {
        #if DEBUG
        if GuideDemo.on { return }   // invented things only, nothing read from iCloud or Photos
        #endif
        guard await ready(), let store else { return }
        // One round at a time: two rounds at once would take the same file twice.
        // A call during a round asks for one more round, so a fresh send still shows up at once.
        guard !refreshing else { refreshAgain = true; return }
        refreshing = true
        defer { refreshing = false }
        repeat {
            refreshAgain = false
            await importFromMac()
            await importFromOther()
            // After taking files, so receipts written just now already show as Delivered.
            records = await Task.detached { store.refresh() }.value
            await measureICloud()
            copies = Set(records.compactMap { copyURL($0) != nil ? $0.id : nil })
            await refreshTargetLine()
            await refreshShots()
        } while refreshAgain
    }
    private var refreshAgain = false

    /// 0.50: has iCloud taken what this device sent? The oldest file it has not taken yet decides.
    private func measureICloud() async {
        ConnectionWatch.shared.check()
        guard let transport, transport.isICloud else { return }
        let toOther = toOther, mine = DeviceKind.current
        let waiting = records.filter { $0.status == .waiting && $0.fromShown == mine }
        let since = await Task.detached { () -> Date? in
            waiting.filter { r in
                let u = (r.to == nil ? transport : toOther ?? transport).inbox.appendingPathComponent(r.inboxName)
                return FileManager.default.fileExists(atPath: u.path) && !CoordinatedFiles.isUploaded(u)
            }.map(\.sentAt).min()
        }.value
        ConnectionWatch.shared.setStuck(ICloudPause.phoneStuck(waitingSince: since, now: Date()))
    }

    /// The line under Send: when the chosen device was last seen (the Mac's heartbeat; the iPhone or iPad while Hand Over is open there).
    func refreshTargetLine() async {
        guard let transport else { return }
        let t = target
        let beat = await Task.detached { t == "Mac" ? transport.readHeartbeat() : transport.lastSeen(kind: t) }.value
        macText = Heartbeat.text(lastSeen: beat, now: Date(), name: t)
        macFresh = Heartbeat.isFresh(lastSeen: beat, now: Date())
    }

    func setTarget(_ t: String) {
        target = t
        UserDefaults.standard.set(t, forKey: "handover.target")
        Task { await refreshTargetLine() }
    }

    private var fromOtherDir: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("From \(other)", isDirectory: true)
    }

    /// Takes what the other device (iPhone or iPad) sent here: copy, check, receipt for its Sent list, then clear from iCloud.
    private func importFromOther() async {
        guard let mine else { return }
        let dir = fromOtherDir
        await Task.detached {
            let fm = FileManager.default
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            for e in (try? mine.list()) ?? [] {
                switch InboxRules.readiness(e) {
                case .ignore: continue
                case .notReady: mine.startDownload(e)
                case .ready:
                    let name = NameClash.unique(e.name) { fm.fileExists(atPath: dir.appendingPathComponent($0).path) }
                    let dest = dir.appendingPathComponent(name)
                    var coordErr: NSError?
                    var ok = false
                    NSFileCoordinator().coordinate(readingItemAt: e.url, options: [], error: &coordErr) { u in
                        ok = (try? fm.copyItem(at: u, to: dest)) != nil
                    }
                    guard ok, fm.contentsEqual(atPath: e.url.path, andPath: dest.path) else { try? fm.removeItem(at: dest); continue }
                    // No receipt, no removal: the sender would wait forever. Leave it, the next round tries again.
                    guard (try? mine.writeReceipt(Receipt(name: e.name, savedAs: name, receivedAt: Date()), for: e.name)) != nil else { try? fm.removeItem(at: dest); continue }
                    mine.removeMeta(for: e.name)
                    CoordinatedFiles.remove(e.url)
                }
            }
            for u in (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.creationDateKey])) ?? [] {
                let d = (try? u.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()
                if History.isExpired(d, now: Date()) { try? fm.removeItem(at: u) }
            }
        }.value
        loadFromMac()
    }

    /// Something new in this list (green heading).
    func hasNew(_ items: [FromMacItem]) -> Bool { items.contains { newNames.contains($0.id) } }

    func refreshShots() async {
        if Screenshots.allowed {
            shotsDenied = false
            shots = await Screenshots.latest()
        } else if Screenshots.status == .denied || Screenshots.status == .restricted {
            shotsDenied = true
        }
    }

    func allowShots() async {
        _ = await Screenshots.requestAccess()
        await refreshShots()
    }

    /// Takes what the Mac put in the outbox into the app; clears it from iCloud once every device has it. Old items (30 days) are cleared.
    private func importFromMac() async {
        guard let transport else { return }
        let dir = fromMacDir
        let me = Self.deviceID
        let kind = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        await Task.detached {
            let fm = FileManager.default
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            // This device says it is here, so the Mac's files wait for it too (iPhone and iPad).
            transport.writeDevice(id: me, kind: kind, date: Date())
            let devices = transport.readDevices()
            for e in (try? transport.listOutbox()) ?? [] {
                switch InboxRules.readiness(e) {
                case .ignore: continue
                case .notReady: transport.startDownloadOutbox(e)
                case .ready:
                    let size = Int64((try? e.url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
                    var taken = transport.takenBy(e)
                    if taken[me] != size {
                        let name = NameClash.unique(e.name) { fm.fileExists(atPath: dir.appendingPathComponent($0).path) }
                        let dest = dir.appendingPathComponent(name)
                        var coordErr: NSError?
                        var ok = false
                        NSFileCoordinator().coordinate(readingItemAt: e.url, options: [], error: &coordErr) { u in
                            ok = (try? fm.copyItem(at: u, to: dest)) != nil
                        }
                        // Only a checked copy counts as taken.
                        guard ok, fm.contentsEqual(atPath: e.url.path, andPath: dest.path) else { try? fm.removeItem(at: dest); continue }
                        transport.markTaken(e, size: size, device: me)
                        taken[me] = size
                    }
                    // The iCloud copy goes once every device seen in 30 days has its own, or after 30 days.
                    let made = (try? e.url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()
                    if OutboxShare.canRemove(size: size, taken: taken, devices: devices, now: Date()) || History.isExpired(made, now: Date()) {
                        transport.removeOutbox(e)
                    }
                }
            }
            for u in (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.creationDateKey])) ?? [] {
                let d = (try? u.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()
                if History.isExpired(d, now: Date()) { try? fm.removeItem(at: u) }
            }
        }.value
        loadFromMac()
    }

    func loadFromMac() {
        let keys: [URLResourceKey] = [.fileSizeKey, .creationDateKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: fromMacDir, includingPropertiesForKeys: keys)) ?? []
        let saved = savedNames
        fromMac = urls.filter { !$0.lastPathComponent.hasPrefix(".") }.map { u in
            let v = try? u.resourceValues(forKeys: Set(keys))
            return FromMacItem(url: u, size: Int64(v?.fileSize ?? 0), date: v?.creationDate ?? Date(),
                               savedToPhotos: ToPhotos.hasPrefix(u.lastPathComponent) && saved.contains(u.lastPathComponent))
        }.sorted { $0.date > $1.date }
        let otherURLs = (try? FileManager.default.contentsOfDirectory(at: fromOtherDir, includingPropertiesForKeys: keys)) ?? []
        let src = other
        fromOther = otherURLs.filter { !$0.lastPathComponent.hasPrefix(".") }.map { u in
            let v = try? u.resourceValues(forKeys: Set(keys))
            return FromMacItem(source: src, url: u, size: Int64(v?.fileSize ?? 0), date: v?.creationDate ?? Date())
        }.sorted { $0.date > $1.date }
        refreshNew()
        Task { await savePendingToPhotos() }
    }

    /// Seen file names live in UserDefaults. The very first time (no key yet) everything already listed counts as seen.
    private func refreshNew() {
        let names = (fromMac + fromOther).map { $0.id }
        let d = UserDefaults.standard
        if d.object(forKey: Self.seenKey) == nil { d.set(names, forKey: Self.seenKey) }
        let seen = Set(d.stringArray(forKey: Self.seenKey) ?? [])
        newNames = NewFromMac.unseen(current: names, seen: seen)
    }

    /// Called when the app leaves the foreground: everything listed now has been seen.
    func markAllSeen() {
        let names = (fromMac + fromOther).map { $0.id }
        UserDefaults.standard.set(names, forKey: Self.seenKey)
        newNames = []
    }

    /// Files from the Mac named "ToPhotos-…" go into the Photos library (add-only access), once.
    private func savePendingToPhotos() async {
        guard !savingToPhotos else { return }
        let pending = fromMac.filter { ToPhotos.hasPrefix($0.url.lastPathComponent) && !$0.savedToPhotos }
        guard !pending.isEmpty else { return }
        savingToPhotos = true
        defer { savingToPhotos = false }
        var status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if status == .notDetermined { status = await PHPhotoLibrary.requestAuthorization(for: .addOnly) }
        guard status == .authorized || status == .limited else {
            let msg = "Hand Over may not save to Photos. Allow it in Settings, Hand Over, Photos."
            if !problems.contains(where: { $0.text == msg }) { problems.append(Problem(msg)) }
            return
        }
        var done = savedNames
        for item in pending {
            let type = UTType(filenameExtension: item.url.pathExtension)
            let resource: PHAssetResourceType
            if type?.conforms(to: .image) == true { resource = .photo }
            else if type?.conforms(to: .movie) == true { resource = .video }
            else { continue }
            let url = item.url, name = item.displayName
            let ok: Bool = await withCheckedContinuation { cont in
                PHPhotoLibrary.shared().performChanges({
                    let o = PHAssetResourceCreationOptions()
                    o.originalFilename = name
                    PHAssetCreationRequest.forAsset().addResource(with: resource, fileURL: url, options: o)
                }) { success, _ in cont.resume(returning: success) }
            }
            if ok { done.insert(item.url.lastPathComponent) }
        }
        savedNames = done
        fromMac = fromMac.map { i in
            var c = i
            c.savedToPhotos = ToPhotos.hasPrefix(i.url.lastPathComponent) && done.contains(i.url.lastPathComponent)
            return c
        }
    }

    func removeFromMac(_ i: FromMacItem) {
        try? FileManager.default.removeItem(at: i.url)
        loadFromMac()
    }

    // MARK: Sending

    func outgoing(_ url: URL, kind: ItemKind, removeAfter: Bool) -> Outgoing {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
        return Outgoing(url: url, kind: kind, size: size, removeAfter: removeAfter)
    }

    /// Asks first when something is over 100 MB; otherwise sends at once.
    func submit(_ items: [Outgoing]) {
        guard !items.isEmpty else { return }
        if items.contains(where: { BigFile.needsWarning(size: $0.size) }) { bigPending = items }
        else { Task { await send(items) } }
    }

    func confirmBig() { let items = bigPending ?? []; bigPending = nil; Task { await send(items) } }
    func cancelBig() {
        for i in bigPending ?? [] where i.removeAfter { try? FileManager.default.removeItem(at: i.url.deletingLastPathComponent()) }
        bigPending = nil
    }

    func sendFiles(_ urls: [URL]) {
        submit(urls.map { u in
            let scoped = u.startAccessingSecurityScopedResource()
            defer { if scoped { u.stopAccessingSecurityScopedResource() } }
            return outgoing(u, kind: ScreenshotGuess.looksLikeScreenshot(u) ? .screenshot : .file, removeAfter: false)
        })
    }

    private func send(_ items: [Outgoing]) async {
        guard await ready(), let base0 = transport, let store else { return }
        // To the Mac: its inbox. To the iPhone or iPad: that device's folder; the Sent entry says where.
        busy = true
        progress = 0
        // Old lines that cannot be tried again go; those with a kept file stay until sent or dismissed.
        problems.removeAll { retry[$0.id] == nil }
        var errors: [Problem] = []
        let n = Double(items.count)
        for (i, item) in items.enumerated() {
            sendingName = item.url.lastPathComponent
            let base = Double(i)
            let dest = item.dest ?? target
            let to: String? = dest == "Mac" ? nil : dest
            let transport: FolderTransport = (to == nil ? base0 : toOther) ?? base0
            do {
                _ = try await Task.detached {
                    try Sender.sendWithRetry(file: item.url, name: item.name, transport: transport, store: store, kind: item.kind, removeSourceAfter: item.removeAfter, to: to, keepCopyIn: Self.copiesDir) { p in
                        Task { @MainActor in self.progress = (base + p) / n }
                    }
                }.value
            } catch {
                let line = "\(item.name ?? item.url.lastPathComponent): \(error.localizedDescription)"
                let p = Problem(line)
                errors.append(p)
                retry[p.id] = item
            }
            progress = (base + 1) / n
        }
        problems.append(contentsOf: errors)
        busy = false
        progress = nil
        await refresh()
    }

    // MARK: Photos

    func sendPicked(_ items: [PhotosPickerItem]) async {
        busy = true
        sendingName = "Loading from Photos…"
        var out: [Outgoing] = []
        var errors: [String] = []
        for item in items {
            if let picked = try? await item.loadTransferable(type: PickedFile.self) {
                let shot = Screenshots.isScreenshot(identifier: item.itemIdentifier) ?? ScreenshotGuess.looksLikeScreenshot(picked.url)
                out.append(outgoing(picked.url, kind: shot ? .screenshot : .file, removeAfter: true))
            } else {
                errors.append("A picture or video could not be loaded from Photos, so it was not sent. If it is in iCloud Photos, wait for it to download and try again.")
            }
        }
        busy = false
        problems = problems.filter { retry[$0.id] != nil } + errors.map { Problem($0) }
        // One picture: Mark first. Several, or a video: straight away.
        if out.count == 1, let o = out.first, UTType(filenameExtension: o.url.pathExtension)?.conforms(to: .image) == true {
            markSource = MarkSource(url: o.url, name: o.url.lastPathComponent, kind: o.kind)
        } else {
            submit(out)
        }
    }

    func markShot(_ s: ShotThumb) async {
        do {
            let u = try await Screenshots.exportOriginal(s.asset)
            markSource = MarkSource(url: u, name: u.lastPathComponent, kind: .screenshot)
        } catch { problems = [Problem("That screenshot could not be opened from Photos. If it is in iCloud Photos, wait for it to download and try again.")] }
    }

    func sendShotNow(_ s: ShotThumb) async {
        do {
            let u = try await Screenshots.exportOriginal(s.asset)
            submit([outgoing(u, kind: .screenshot, removeAfter: true)])
        } catch { problems = [Problem("That screenshot could not be opened from Photos. If it is in iCloud Photos, wait for it to download and try again.")] }
    }

    /// Done on the Mark screen: send in one go.
    func finishMark(_ src: MarkSource, _ outcome: MarkOutcome) {
        markSource = nil
        switch outcome {
        case .original:
            submit([outgoing(src.url, kind: src.kind, removeAfter: true)])
        case .marked(let data):
            let stem = (src.name as NSString).deletingPathExtension
            let dir = src.url.deletingLastPathComponent()
            let dest = dir.appendingPathComponent("\(stem) marked.png")
            do {
                try data.write(to: dest)
                try? FileManager.default.removeItem(at: src.url)
                submit([outgoing(dest, kind: src.kind, removeAfter: true)])
            } catch { problems = [Problem("The marked picture could not be saved on the phone, so it was not sent.")] }
        }
    }

    func cancelMark(_ src: MarkSource) {
        markSource = nil
        try? FileManager.default.removeItem(at: src.url.deletingLastPathComponent())
    }

    func remove(_ r: SentRecord) {
        // Off the main thread: a coordinated iCloud removal can wait a moment for iCloud (0.22).
        if let store { Task.detached { store.remove(r) } }
        records.removeAll { $0.id == r.id }
    }
}

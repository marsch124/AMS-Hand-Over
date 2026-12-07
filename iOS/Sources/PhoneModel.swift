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
}

/// A file the Mac sent to the phone, now kept in the app.
struct FromMacItem: Identifiable, Equatable {
    var id: String { url.lastPathComponent }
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
    @Published var problems: [String] = []
    @Published var busy = false
    /// While sending: 0...1 over everything in this round, and what is being sent.
    @Published var progress: Double?
    @Published var sendingName = ""
    @Published var macText = "Mac not seen yet"
    @Published var macFresh = false
    @Published var fromMac: [FromMacItem] = []
    @Published var shots: [ShotThumb] = []
    @Published var shotsDenied = false
    @Published var markSource: MarkSource?
    /// Files over 100 MB wait here for Send or Cancel.
    @Published var bigPending: [Outgoing]?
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

    private var fromMacDir: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("From Mac", isDirectory: true)
    }

    func ready() async -> Bool {
        if transport != nil { return true }
        do {
            let t = try await TransportFactory.make(fallbackLocal: fallbackLocal)
            transport = t; store = SentStore(transport: t)
            return true
        } catch {
            problems = [error.localizedDescription]
            return false
        }
    }

    // MARK: Refresh

    func refresh() async {
        guard await ready(), let store, let transport else { return }
        records = await Task.detached { store.refresh() }.value
        let beat = await Task.detached { transport.readHeartbeat() }.value
        macText = Heartbeat.text(lastSeen: beat, now: Date())
        macFresh = Heartbeat.isFresh(lastSeen: beat, now: Date())
        await importFromMac()
        await refreshShots()
    }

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
        refreshNew()
        Task { await savePendingToPhotos() }
    }

    /// Seen file names live in UserDefaults. The very first time (no key yet) everything already listed counts as seen.
    private func refreshNew() {
        let names = fromMac.map { $0.id }
        let d = UserDefaults.standard
        if d.object(forKey: Self.seenKey) == nil { d.set(names, forKey: Self.seenKey) }
        let seen = Set(d.stringArray(forKey: Self.seenKey) ?? [])
        newNames = NewFromMac.unseen(current: names, seen: seen)
    }

    /// Called when the app leaves the foreground: everything listed now has been seen.
    func markAllSeen() {
        let names = fromMac.map { $0.id }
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
            if !problems.contains(msg) { problems.append(msg) }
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
        guard await ready(), let transport, let store else { return }
        busy = true
        progress = 0
        problems = []
        var errors: [String] = []
        let n = Double(items.count)
        for (i, item) in items.enumerated() {
            sendingName = item.url.lastPathComponent
            let base = Double(i)
            do {
                _ = try await Task.detached {
                    try Sender.sendWithRetry(file: item.url, transport: transport, store: store, kind: item.kind, removeSourceAfter: item.removeAfter) { p in
                        Task { @MainActor in self.progress = (base + p) / n }
                    }
                }.value
            } catch { errors.append(error.localizedDescription) }
            progress = (base + 1) / n
        }
        problems = errors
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
        problems = errors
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
        } catch { problems = ["That screenshot could not be opened from Photos. If it is in iCloud Photos, wait for it to download and try again."] }
    }

    func sendShotNow(_ s: ShotThumb) async {
        do {
            let u = try await Screenshots.exportOriginal(s.asset)
            submit([outgoing(u, kind: .screenshot, removeAfter: true)])
        } catch { problems = ["That screenshot could not be opened from Photos. If it is in iCloud Photos, wait for it to download and try again."] }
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
            } catch { problems = ["The marked picture could not be saved on the phone, so it was not sent."] }
        }
    }

    func cancelMark(_ src: MarkSource) {
        markSource = nil
        try? FileManager.default.removeItem(at: src.url.deletingLastPathComponent())
    }

    func remove(_ r: SentRecord) {
        store?.remove(r)
        records.removeAll { $0.id == r.id }
    }
}

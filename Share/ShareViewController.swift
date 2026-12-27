import UIKit
import SwiftUI
import UniformTypeIdentifiers
import HandOverCore

/// "Hand Over" in the Share sheet: sends at once (to the last choice: Mac or the other device), no extra screen, except for
/// pictures (1 to 10), which open straight in the Mark screen (0.37) with two icon buttons, the other device and the Mac:
/// a tap sends the picture there. A small note always names where it went.
final class ShareViewController: UIViewController {
    private let state = ShareState()

    override func viewDidLoad() {
        DeviceKind.current = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        state.target = ShareRule.target(stored: UserDefaults.standard.string(forKey: ShareState.targetKey), device: DeviceKind.current)
        super.viewDidLoad()
        ConnectionWatch.shared.start()
        let host = UIHostingController(rootView: ShareView(state: state, close: { [weak self] in self?.finish() },
                                                    sendNow: { [weak self] in self?.sendOffered() }, mark: { [weak self] in self?.startMark() }))
        host.view.backgroundColor = .clear
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
        Task { await run() }
    }

    private func finish() {
        for u in state.staged { try? FileManager.default.removeItem(at: u.url.deletingLastPathComponent()) }
        extensionContext?.completeRequest(returningItems: nil)
    }

    private func run() async {
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
        let stage = FileManager.default.temporaryDirectory.appendingPathComponent("share-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: stage, withIntermediateDirectories: true)
        var files: [Staged] = []
        for p in providers { if let s = await Self.stage(p, in: stage) { files.append(s) } }
        state.staged = files
        guard !files.isEmpty else { state.message = "Nothing in this share can be handed over."; state.phase = .failed; return }
        // 1 to 10 pictures and nothing else: offer Mark next to Send. Anything else is sent at once, to the last choice.
        let pictures = files.filter { UTType(filenameExtension: $0.url.pathExtension)?.conforms(to: .image) == true }.count
        if ShareRule.offersMark(pictures: pictures, shared: providers.count), files.count == pictures {
            // Straight into marking (0.37): the sheet must be on screen before the Mark screen can open over it.
            for _ in 0..<50 where view.window == nil { try? await Task.sleep(nanoseconds: 100_000_000) }
            if view.window == nil { state.phase = .offer; return }   // safety net: the old screen with To, Mark and Send
            startMark()
            return
        }
        await proceed(files)
    }

    private func sendOffered() { let files = state.staged; Task { await proceed(files) } }

    private func proceed(_ files: [Staged]) async {
        // Over 100 MB: ask first (the only time this sheet asks anything).
        let total = files.reduce(Int64(0)) { $0 + $1.size }
        if files.contains(where: { BigFile.needsWarning(size: $0.size) }) {
            guard await confirmBig(total: total) else { finish(); return }
        }
        await send(files)
    }

    // MARK: Marking one picture, or each of several

    private var sendChain: Task<Void, Never>?
    private var sentCount = 0
    private var sendErrors: [String] = []
    private var routeCache: (target: String, transport: FolderTransport, store: SentStore)?
    private var sentURLs: [URL] = []
    /// The sends went into iCloud (not a local test folder): only then is there an upload to wait for.
    private var sentToICloud = false
    /// The places pictures of this marking round went to, in order (for the done note).
    private var usedTargets: [String] = []

    private func startMark() {
        guard !state.staged.isEmpty else { return }
        sentCount = 0; sendErrors = []; sendChain = nil; usedTargets = []
        state.markIndex = 0
        // Big pictures are shown smaller (the extension has little memory); the sent picture keeps up to 24 megapixels.
        // One picture is on screen at a time; the next one is loaded only when this one is done.
        let root = MarkSequence(state: state, done: { [weak self] in self?.markDone($0, for: $1) }, skip: { [weak self] in self?.advance() },
                                cancel: { [weak self] in self?.markCancel() })
        let host = UIHostingController(rootView: root)
        host.modalPresentationStyle = .fullScreen
        present(host, animated: true)
    }

    private func markDone(_ outcome: MarkOutcome, for url: URL) {
        // Only the picture on screen counts: a late second tap from the previous picture is ignored.
        guard state.staged.indices.contains(state.markIndex), state.staged[state.markIndex].url == url else { return }
        let f = state.staged[state.markIndex]
        var toSend = f
        if case .marked(let data) = outcome {
            let stem = (f.url.lastPathComponent as NSString).deletingPathExtension
            let dest = f.url.deletingLastPathComponent().appendingPathComponent("\(stem) marked.png")
            if (try? data.write(to: dest)) != nil {
                try? FileManager.default.removeItem(at: f.url)
                toSend = Self.staged(dest, f.kind)
                state.staged[state.markIndex] = toSend   // the original is gone: keep the list pointing at the marked file
            } else {
                sendErrors.append("The marked picture could not be saved on the phone, so it was not sent.")
                advance()
                return
            }
        }
        let target = state.target   // set by the iPad or Mac button just before
        let prev = sendChain
        sendChain = Task { [weak self] in
            await prev?.value
            await self?.sendMarked(toSend, to: target)
        }
        advance()
    }

    /// One picture of a marking round: asks first when it is over 100 MB, then sends it to the chosen place.
    private func sendMarked(_ f: Staged, to target: String) async {
        if BigFile.needsWarning(size: f.size), await !confirmBig(total: f.size) { return }
        do {
            try await deliver(f, to: target); sentCount += 1
            if !usedTargets.contains(target) { usedTargets.append(target) }
        }
        catch { if !sendErrors.contains(error.localizedDescription) { sendErrors.append(error.localizedDescription) } }
    }

    private func advance() {
        state.markIndex += 1
        guard state.markIndex >= state.staged.count else { return }
        endMark()
    }

    /// Cancel: nothing more is sent. With nothing sent yet the Share sheet closes (0.37: there is no offer screen to go back to).
    private func markCancel() { endMark() }

    private func endMark() {
        let chain = sendChain
        Task {
            await chain?.value
            dismiss(animated: true)
            if sentCount > 0 || !sendErrors.isEmpty { report(total: state.staged.count) }
            else { finish() }   // cancelled, or every picture skipped
        }
    }

    private func report(total: Int) {
        if !usedTargets.isEmpty { state.target = usedTargets.joined(separator: " and ") }
        if !sendErrors.isEmpty {
            let head = sentCount > 0 ? ShareRule.doneNote(sent: sentCount, of: total, target: state.target) + ".\n" : ""
            state.message = head + sendErrors.joined(separator: "\n")
            state.phase = .failed
            return
        }
        Task {
            await waitForUpload()
            state.doneText = ShareRule.doneNote(sent: sentCount, of: total, target: state.target, paused: state.paused)
            state.phase = .done
            try? await Task.sleep(nanoseconds: UInt64(UploadNote.showSeconds(paused: state.paused) * 1_000_000_000))
            finish()
        }
    }

    private func confirmBig(total: Int64) async -> Bool {
        await withCheckedContinuation { cont in
            let a = UIAlertController(title: "This is a big file",
                                      message: "Something is over 100 MB (\(ByteCountFormatter.string(fromByteCount: total, countStyle: .file)) in all). Send it?",
                                      preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in cont.resume(returning: false) })
            a.addAction(UIAlertAction(title: "Send", style: .default) { _ in cont.resume(returning: true) })
            (presentedViewController ?? self).present(a, animated: true)
        }
    }

    // MARK: Sending

    /// The inbox to use for the chosen target (the Mac's, or the other device's own folder), and the Sent list.
    private func route(_ target: String) async throws -> (FolderTransport, SentStore) {
        if let c = routeCache, c.target == target { return (c.transport, c.store) }
        let base = try await TransportFactory.make(fallbackLocal: Self.fallbackLocal)
        let store = SentStore(transport: base)
        let t = target == "Mac" ? base : DeviceChannel.transport(root: base.root, isICloud: base.isICloud, to: target)
        routeCache = (target, t, store)
        return (t, store)
    }

    /// Sends one file (a quiet retry 3 times inside); the Sent entry says where it went.
    private func deliver(_ f: Staged, to target: String) async throws {
        let (transport, store) = try await route(target)
        let to = ShareRule.recordTo(target)
        let record = try await Task.detached {
            try Sender.sendWithRetry(file: f.url, transport: transport, store: store, kind: f.kind, removeSourceAfter: true, to: to) { p in
                Task { @MainActor in self.state.progress = p }
            }
        }.value
        sentURLs.append(transport.inbox.appendingPathComponent(record.inboxName))
        if transport.isICloud { sentToICloud = true }
    }

    /// Waits (at most UploadNote.maxWait) until iCloud has every sent file, so the note can say whether it has left
    /// this device (0.22). Files outside iCloud (tests) count as done.
    private func waitForUpload() async {
        let urls = sentURLs
        sentURLs = []
        guard !urls.isEmpty, sentToICloud else { return }
        state.progress = 0
        state.phase = .sending
        state.uploading = true
        let began = Date()
        var done = false
        // Low Data Mode or no internet (0.49): iCloud will not move, so the wait is short and the note says why.
        while !done && Date().timeIntervalSince(began) < UploadNote.wait(ConnectionWatch.shared.pause) {
            done = await Task.detached { urls.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) || CoordinatedFiles.isUploaded($0) } }.value
            if !done { try? await Task.sleep(nanoseconds: 500_000_000) }
        }
        state.uploading = false
        let pause = done ? nil : ConnectionWatch.shared.pause
        state.paused = pause != nil
        state.doneSub = UploadNote.line(uploaded: done, target: state.target, pause: pause)
    }

    private func send(_ files: [Staged]) async {
        state.phase = .sending
        var errors: [String] = []
        var failed: [Staged] = []
        var sent = 0
        for f in files {
            do { try await deliver(f, to: state.target); sent += 1 }
            catch { if !errors.contains(error.localizedDescription) { errors.append(error.localizedDescription) }; failed.append(f) }
        }
        if errors.isEmpty {
            await waitForUpload()
            state.doneText = ShareRule.doneNote(sent: sent, of: files.count, target: state.target, paused: state.paused)
            state.phase = .done
            try? await Task.sleep(nanoseconds: UInt64(UploadNote.showSeconds(paused: state.paused) * 1_000_000_000))
            finish()
        } else { state.staged = failed; state.message = errors.joined(separator: "\n"); state.phase = .failed }
    }

    private static var fallbackLocal: URL? {
        #if HANDOVER_LOCAL
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("HandOverLocal")
        #else
        return nil
        #endif
    }

    // MARK: Collecting

    struct Staged: Equatable { var url: URL; var kind: ItemKind; var size: Int64 }

    private static func staged(_ url: URL, _ kind: ItemKind) -> Staged {
        Staged(url: url, kind: kind, size: (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0)
    }

    /// Turns one shared thing into a file in `dir`: a file or picture is copied, a web link becomes a .webloc, text a .txt.
    private static func stage(_ p: NSItemProvider, in dir: URL) async -> Staged? {
        let fm = FileManager.default
        func unique(_ name: String) -> URL {
            let n = NameClash.unique(name) { fm.fileExists(atPath: dir.appendingPathComponent($0).path) }
            return dir.appendingPathComponent(n)
        }
        if p.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            let item = try? await p.loadItem(forTypeIdentifier: UTType.url.identifier)
            if let url = item as? URL {
                if url.isFileURL {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    let dest = unique(url.lastPathComponent)
                    guard (try? fm.copyItem(at: url, to: dest)) != nil else { return nil }
                    return staged(dest, ScreenshotGuess.looksLikeScreenshot(dest) ? .screenshot : .file)
                }
                let plist: [String: Any] = ["URL": url.absoluteString]
                let host = url.host ?? "link"
                let dest = unique("Link \(host).webloc")
                guard let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0),
                      (try? data.write(to: dest)) != nil else { return nil }
                return staged(dest, .link)
            }
        }
        if p.hasItemConformingToTypeIdentifier(UTType.data.identifier) {
            return await withCheckedContinuation { cont in
                p.loadFileRepresentation(forTypeIdentifier: UTType.data.identifier) { url, _ in
                    guard let url else { cont.resume(returning: nil); return }
                    let dest = unique(p.suggestedName.map { name in
                        url.pathExtension.isEmpty || (name as NSString).pathExtension == url.pathExtension ? name : "\(name).\(url.pathExtension)"
                    } ?? url.lastPathComponent)
                    guard (try? fm.copyItem(at: url, to: dest)) != nil else { cont.resume(returning: nil); return }
                    cont.resume(returning: staged(dest, ScreenshotGuess.looksLikeScreenshot(dest) ? .screenshot : .file))
                }
            }
        }
        if p.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            let item = try? await p.loadItem(forTypeIdentifier: UTType.plainText.identifier)
            if let text = item as? String {
                let dest = unique("Text \(Date().formatted(.iso8601.year().month().day())).txt")
                guard (try? text.write(to: dest, atomically: true, encoding: .utf8)) != nil else { return nil }
                return staged(dest, .text)
            }
        }
        return nil
    }
}

@MainActor
final class ShareState: ObservableObject {
    enum Phase { case reading, offer, sending, done, failed }
    /// The extension keeps its own last choice (it shares no settings with the app).
    static let targetKey = "handover.target"
    @Published var staged: [ShareViewController.Staged] = []
    @Published var phase: Phase = .reading
    @Published var progress: Double = 0
    @Published var message: String?
    @Published var doneText = "Handed over"
    /// The line under the tick: in iCloud already, or iCloud is slow (0.22).
    @Published var doneSub = ""
    /// The files are written; waiting for iCloud to take them.
    @Published var uploading = false
    /// The last note says why iCloud waits (0.49); it stays a little longer.
    var paused = false
    /// Where it goes: "Mac" or the other device ("iPad" on the iPhone, "iPhone" on the iPad).
    @Published var target = "Mac"
    /// Which picture the marking round is on (0-based).
    @Published var markIndex = 0
    var other: String { DeviceKind.other(of: DeviceKind.current) }
    func setTarget(_ t: String) { target = t; UserDefaults.standard.set(t, forKey: Self.targetKey) }
}

/// The marking round: the Mark screen for one picture at a time; with several, a bar says "Picture 1 of 3" and has Skip.
struct MarkSequence: View {
    @ObservedObject var state: ShareState
    let done: (MarkOutcome, URL) -> Void
    let skip: () -> Void
    let cancel: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            if state.staged.count > 1 {
                HStack {
                    Text("Picture \(min(state.markIndex + 1, state.staged.count)) of \(state.staged.count)")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.mark).accessibilityIdentifier("share.markcount")
                    Spacer()
                    Button("Skip", action: skip).buttonStyle(.bordered).tint(.secondary).controlSize(.small).accessibilityIdentifier("share.skip")
                }
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Color(.systemGroupedBackground))
            }
            if state.staged.indices.contains(state.markIndex) {
                let f = state.staged[state.markIndex]
                MarkView(source: MarkSource(url: f.url, name: f.url.lastPathComponent, kind: f.kind), sendTitle: "Send to \(state.target)",
                         sendTargets: ShareRule.sendTargets(device: DeviceKind.current), sendTo: { state.setTarget($0) },
                         displayMaxSide: 2048, exportMaxPixels: 24_000_000, keepsHistory: false, done: { done($0, f.url) }, cancel: cancel)
                    .id(f.url)
            }
        }
    }
}

/// A small note in the middle of the sheet; no buttons unless something went wrong.
struct ShareView: View {
    @ObservedObject var state: ShareState
    let close: () -> Void
    var sendNow: () -> Void = {}
    var mark: () -> Void = {}

    var body: some View {
        VStack(spacing: 10) {
            switch state.phase {
            case .reading, .sending:
                ProgressView()
                Text(state.phase == .reading ? "Reading what you shared…" : state.uploading ? ShareRule.uploadingNote : ShareRule.sendingNote(state.target)).font(.headline)
                if state.phase == .sending && state.progress > 0 { ProgressView(value: state.progress).tint(Palette.send).frame(maxWidth: 200) }
            case .offer:
                let many = state.staged.count > 1
                Image(systemName: many ? "photo.on.rectangle" : "photo").font(.system(size: 110)).foregroundStyle(Palette.mark)
                Text(many ? "Send these \(state.staged.count) pictures" : "Send this picture").font(.headline)
                HStack(spacing: 8) {
                    Text("To").font(.subheadline).foregroundStyle(.secondary)
                    Picker("To", selection: Binding(get: { state.target }, set: { state.setTarget($0) })) {
                        Label("Mac", systemImage: "desktopcomputer").tag("Mac")
                        Label(state.other, systemImage: state.other == "iPad" ? "ipad" : "iphone").tag(state.other)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("share.target")
                }
                .frame(maxWidth: 320)
                VStack(spacing: 10) {
                    Button { mark() } label: {
                        Label(many ? "Mark each one" : "Mark", systemImage: "pencil.tip.crop.circle").font(.title3.weight(.semibold))
                            .imageScale(.large).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(Palette.mark).accessibilityIdentifier("share.mark")
                    Button { sendNow() } label: {
                        Label(many ? "Send all" : "Send to \(state.target)", systemImage: "paperplane.fill").font(.title3.weight(.semibold))
                            .imageScale(.large).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(Palette.send).accessibilityIdentifier("share.send")
                }
                .controlSize(.large).frame(maxWidth: 320)
                Button("Cancel", action: close).font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("share.cancel")
            case .done:
                Image(systemName: state.paused ? "clock" : "checkmark.circle.fill").font(.system(size: 40))
                    .foregroundStyle(state.paused ? Palette.waiting : Palette.delivered)
                Text(state.doneText).font(.headline)
                Text(state.doneSub.isEmpty ? UploadNote.line(uploaded: true, target: state.target) : state.doneSub).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            case .failed:
                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 36)).foregroundStyle(Palette.problem)
                Text(state.message ?? "Something went wrong.").font(.subheadline).multilineTextAlignment(.center)
                Button("Close", action: close).buttonStyle(.borderedProminent).tint(Palette.send).accessibilityIdentifier("share.close")
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
        .accessibilityIdentifier("share.status")
    }
}

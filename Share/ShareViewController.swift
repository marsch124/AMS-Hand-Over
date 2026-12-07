import UIKit
import SwiftUI
import UniformTypeIdentifiers
import HandOverCore

/// "Hand Over" in the Share sheet: sends at once, no extra screen. A small note shows it is on its way.
final class ShareViewController: UIViewController {
    private let state = ShareState()

    override func viewDidLoad() {
        DeviceKind.current = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        super.viewDidLoad()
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
        // Exactly one picture: offer Mark next to Send. Anything else is sent at once, as before.
        if providers.count == 1, files.count == 1, UTType(filenameExtension: files[0].url.pathExtension)?.conforms(to: .image) == true {
            state.phase = .offer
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

    // MARK: Marking one picture

    private func startMark() {
        guard let f = state.staged.first else { return }
        let src = MarkSource(url: f.url, name: f.url.lastPathComponent, kind: f.kind)
        // Big pictures are shown smaller (the extension has little memory); the sent picture keeps up to 24 megapixels.
        let view = MarkView(source: src, sendTitle: "Send", displayMaxSide: 2048, exportMaxPixels: 24_000_000, keepsHistory: false,
                            done: { [weak self] outcome in self?.markDone(f, outcome) },
                            cancel: { [weak self] in self?.dismiss(animated: true) })
        let host = UIHostingController(rootView: view)
        host.modalPresentationStyle = .fullScreen
        present(host, animated: true)
    }

    private func markDone(_ f: Staged, _ outcome: MarkOutcome) {
        var files = [f]
        if case .marked(let data) = outcome {
            let stem = (f.url.lastPathComponent as NSString).deletingPathExtension
            let dest = f.url.deletingLastPathComponent().appendingPathComponent("\(stem) marked.png")
            guard (try? data.write(to: dest)) != nil else {
                dismiss(animated: true)
                state.message = "The marked picture could not be saved on the phone, so it was not sent."
                state.phase = .failed
                return
            }
            try? FileManager.default.removeItem(at: f.url)
            files = [Self.staged(dest, f.kind)]
        }
        state.staged = files
        dismiss(animated: true)
        Task { await proceed(files) }
    }

    private func confirmBig(total: Int64) async -> Bool {
        await withCheckedContinuation { cont in
            let a = UIAlertController(title: "This is a big file",
                                      message: "Something is over 100 MB (\(ByteCountFormatter.string(fromByteCount: total, countStyle: .file)) in all). Send it?",
                                      preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in cont.resume(returning: false) })
            a.addAction(UIAlertAction(title: "Send", style: .default) { _ in cont.resume(returning: true) })
            present(a, animated: true)
        }
    }

    private func send(_ files: [Staged]) async {
        state.phase = .sending
        do {
            let transport = try await TransportFactory.make(fallbackLocal: Self.fallbackLocal)
            let store = SentStore(transport: transport)
            var errors: [String] = []
            var failed: [Staged] = []
            for f in files {
                do {
                    _ = try await Task.detached {
                        try Sender.sendWithRetry(file: f.url, transport: transport, store: store, kind: f.kind, removeSourceAfter: true) { p in
                            Task { @MainActor in self.state.progress = p }
                        }
                    }.value
                } catch { errors.append(error.localizedDescription); failed.append(f) }
            }
            if errors.isEmpty {
                state.phase = .done
                try? await Task.sleep(nanoseconds: 900_000_000)
                finish()
            } else { state.staged = failed; state.message = errors.joined(separator: "\n"); state.phase = .failed }
        } catch {
            state.message = error.localizedDescription
            state.phase = .failed
        }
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
    @Published var staged: [ShareViewController.Staged] = []
    @Published var phase: Phase = .reading
    @Published var progress: Double = 0
    @Published var message: String?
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
                Text(state.phase == .reading ? "Reading what you shared…" : "Sending to your Mac…").font(.headline)
                if state.phase == .sending && state.progress > 0 { ProgressView(value: state.progress).tint(Palette.send).frame(maxWidth: 200) }
            case .offer:
                Image(systemName: "photo").font(.system(size: 110)).foregroundStyle(Palette.mark)
                Text("Send this picture to your Mac").font(.headline)
                VStack(spacing: 10) {
                    Button { mark() } label: {
                        Label("Mark", systemImage: "pencil.tip.crop.circle").font(.title3.weight(.semibold))
                            .imageScale(.large).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(Palette.mark).accessibilityIdentifier("share.mark")
                    Button { sendNow() } label: {
                        Label("Send", systemImage: "paperplane.fill").font(.title3.weight(.semibold))
                            .imageScale(.large).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(Palette.send).accessibilityIdentifier("share.send")
                }
                .controlSize(.large).frame(maxWidth: 320)
                Button("Cancel", action: close).font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("share.cancel")
            case .done:
                Image(systemName: "checkmark.circle.fill").font(.system(size: 40)).foregroundStyle(Palette.delivered)
                Text("Handed over").font(.headline)
                Text("It shows as Waiting in the app until the Mac has it.").font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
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

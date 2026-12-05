import UIKit
import SwiftUI
import UniformTypeIdentifiers
import HandOverCore

/// "Hand Over" in the Share sheet: collects what is shared, then Send copies it into the iCloud outbox.
final class ShareViewController: UIViewController {
    private let state = ShareState()

    override func viewDidLoad() {
        super.viewDidLoad()
        let host = UIHostingController(rootView: ShareView(state: state, send: { [weak self] in self?.send() }, cancel: { [weak self] in self?.finish() }))
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)
        Task { await collect() }
    }

    private func finish() {
        for u in state.staged { try? FileManager.default.removeItem(at: u.deletingLastPathComponent()) }
        extensionContext?.completeRequest(returningItems: nil)
    }

    private func collect() async {
        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] }
        let stage = FileManager.default.temporaryDirectory.appendingPathComponent("share-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: stage, withIntermediateDirectories: true)
        var files: [URL] = []
        for p in providers {
            if let u = await Self.stage(p, in: stage) { files.append(u) }
        }
        state.staged = files
        state.loading = false
        if files.isEmpty { state.message = "Nothing in this share can be handed over." }
    }

    /// Turns one shared thing into a file in `dir`: a file or picture is copied, a web link becomes a .webloc, text a .txt.
    private static func stage(_ p: NSItemProvider, in dir: URL) async -> URL? {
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
                    return (try? fm.copyItem(at: url, to: dest)) != nil ? dest : nil
                }
                let plist: [String: Any] = ["URL": url.absoluteString]
                let host = url.host ?? "link"
                let dest = unique("Link \(host).webloc")
                guard let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) else { return nil }
                return (try? data.write(to: dest)) != nil ? dest : nil
            }
        }
        if p.hasItemConformingToTypeIdentifier(UTType.data.identifier) {
            return await withCheckedContinuation { cont in
                p.loadFileRepresentation(forTypeIdentifier: UTType.data.identifier) { url, _ in
                    guard let url else { cont.resume(returning: nil); return }
                    let dest = unique(p.suggestedName.map { name in
                        url.pathExtension.isEmpty || (name as NSString).pathExtension == url.pathExtension ? name : "\(name).\(url.pathExtension)"
                    } ?? url.lastPathComponent)
                    cont.resume(returning: (try? fm.copyItem(at: url, to: dest)) != nil ? dest : nil)
                }
            }
        }
        if p.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
            let item = try? await p.loadItem(forTypeIdentifier: UTType.plainText.identifier)
            if let text = item as? String {
                let dest = unique("Text \(Date().formatted(.iso8601.year().month().day())).txt")
                return (try? text.write(to: dest, atomically: true, encoding: .utf8)) != nil ? dest : nil
            }
        }
        return nil
    }

    private func send() {
        guard !state.sending else { return }
        state.sending = true
        state.message = nil
        let files = state.staged
        Task {
            do {
                let transport = try await TransportFactory.make(fallbackLocal: Self.fallbackLocal)
                let store = SentStore(transport: transport)
                var errors: [String] = []
                var failed: [URL] = []
                for f in files {
                    do { _ = try await Task.detached { try Sender.send(file: f, transport: transport, store: store, removeSourceAfter: true) }.value }
                    catch { errors.append(error.localizedDescription); failed.append(f) }
                }
                if errors.isEmpty { state.done = true; try? await Task.sleep(nanoseconds: 700_000_000); finish() }
                else { state.staged = failed; state.message = errors.joined(separator: "\n"); state.sending = false }
            } catch {
                state.message = error.localizedDescription
                state.sending = false
            }
        }
    }

    private static var fallbackLocal: URL? {
        #if HANDOVER_LOCAL
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("HandOverLocal")
        #else
        return nil
        #endif
    }
}

@MainActor
final class ShareState: ObservableObject {
    @Published var staged: [URL] = []
    @Published var loading = true
    @Published var sending = false
    @Published var done = false
    @Published var message: String?
}

struct ShareView: View {
    @ObservedObject var state: ShareState
    let send: () -> Void
    let cancel: () -> Void

    var body: some View {
        NavigationStack {
            List {
                if state.loading {
                    HStack(spacing: 8) { ProgressView(); Text("Reading what you shared…") }
                }
                ForEach(state.staged, id: \.self) { u in
                    Label { Text(u.lastPathComponent).lineLimit(2) } icon: { Image(systemName: "doc").foregroundStyle(Palette.send) }
                }
                if let m = state.message {
                    Label { Text(m).font(.subheadline) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.problem) }
                }
                if state.done {
                    Label("Handed over. It shows as Waiting in the app until the Mac has it.", systemImage: "checkmark.circle.fill").foregroundStyle(Palette.delivered)
                }
            }
            .environment(\.defaultMinListRowHeight, 28)
            .navigationTitle("Hand Over")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: cancel).accessibilityIdentifier("share.cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send", action: send).disabled(state.staged.isEmpty || state.sending || state.done).accessibilityIdentifier("share.send")
                }
            }
        }
    }
}

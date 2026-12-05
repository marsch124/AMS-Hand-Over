import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import HandOverCore

/// A photo or video from the picker, copied to a temporary file.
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

@MainActor
final class PhoneModel: ObservableObject {
    @Published var records: [SentRecord] = []
    @Published var problems: [String] = []
    @Published var busy = false
    private var transport: FolderTransport?
    private var store: SentStore?

    /// Dev builds (no iCloud entitlement) use a local folder inside the app; production uses iCloud.
    private var fallbackLocal: URL? {
        #if HANDOVER_LOCAL
        return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("HandOverLocal")
        #else
        return nil
        #endif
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

    func refresh() async {
        guard await ready(), let store else { return }
        records = await Task.detached { store.refresh() }.value
    }

    func send(_ urls: [URL], removeSourceAfter: Bool) async {
        guard await ready(), let transport, let store else { return }
        busy = true
        problems = []
        var errors: [String] = []
        for u in urls {
            do {
                _ = try await Task.detached { try Sender.send(file: u, transport: transport, store: store, removeSourceAfter: removeSourceAfter) }.value
            } catch { errors.append(error.localizedDescription) }
        }
        problems = errors
        busy = false
        await refresh()
    }

    func sendPhotos(_ items: [PhotosPickerItem]) async {
        var urls: [URL] = []
        var errors: [String] = []
        busy = true
        for item in items {
            if let picked = try? await item.loadTransferable(type: PickedFile.self) {
                urls.append(picked.url)
            } else {
                errors.append("A picture or video could not be loaded from Photos, so it was not sent. If it is in iCloud Photos, wait for it to download and try again.")
            }
        }
        if !urls.isEmpty { await send(urls, removeSourceAfter: true) }
        if !errors.isEmpty { problems += errors }
        busy = false
    }

    func remove(_ r: SentRecord) {
        store?.remove(r)
        records.removeAll { $0.id == r.id }
    }
}

import SwiftUI
import AppKit
import ServiceManagement
import HandOverCore

final class MacModel: ObservableObject {
    static let shared = MacModel()
    @Published var settings: MacSettings
    @Published var recent: [RecentItem]
    @Published var problem: String?
    var transport: FolderTransport?
    private var receiver: Receiver?
    private var scopedURL: URL?
    private let defaults = UserDefaults.standard

    init() {
        if let d = defaults.data(forKey: "settings"), let s = try? JSONDecoder().decode(MacSettings.self, from: d) { settings = s } else { settings = .fresh }
        if let d = defaults.data(forKey: "recent"), let r = try? JSONDecoder().decode([RecentItem].self, from: d) { recent = r } else { recent = [] }
    }

    /// The saved settings, read straight from the defaults so the scan thread can use them too.
    private var stored: MacSettings {
        if let d = UserDefaults.standard.data(forKey: "settings"), let s = try? JSONDecoder().decode(MacSettings.self, from: d) { return s }
        return .fresh
    }

    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.2" }

    /// Where received files go: a launch argument (demo), the picked folder, or ~/Downloads/Hand Over.
    var destination: URL {
        if let p = UserDefaults.standard.string(forKey: "handoverDestination"), !p.isEmpty { return URL(fileURLWithPath: p, isDirectory: true) }
        let s = stored
        if let b = s.destinationBookmark {
            var stale = false
            if let u = try? URL(resolvingBookmarkData: b, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &stale) {
                if scopedURL != u { scopedURL?.stopAccessingSecurityScopedResource(); _ = u.startAccessingSecurityScopedResource(); scopedURL = u }
                return u
            }
        }
        if let p = s.destinationPath { return URL(fileURLWithPath: p, isDirectory: true) }
        return Self.defaultDestination
    }

    static var defaultDestination: URL {
        (FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads"))
            .appendingPathComponent("Hand Over", isDirectory: true)
    }

    var fallbackLocal: URL? {
        #if HANDOVER_LOCAL
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/AMS Hand Over/Local")
        #else
        return nil
        #endif
    }

    /// Opens the transport (iCloud or the local folder) and returns the receiver.
    func start() async -> Receiver? {
        if let receiver { return receiver }
        do {
            let t = try await TransportFactory.make(fallbackLocal: fallbackLocal)
            transport = t
            let r = Receiver(transport: t, destination: { [weak self] in self?.destination ?? MacModel.defaultDestination },
                             textSink: { text in
                                 // Text and links go straight onto the clipboard.
                                 let pb = NSPasteboard.general
                                 pb.clearContents()
                                 pb.setString(text, forType: .string)
                             })
            receiver = r
            problem = nil
            return r
        } catch {
            problem = error.localizedDescription
            return nil
        }
    }

    func save(_ s: MacSettings) {
        let loginChanged = s.openAtLogin != settings.openAtLogin
        let binTurnedOn = s.binOldFolders && !settings.binOldFolders
        settings = s
        if let d = try? JSONEncoder().encode(s) { defaults.set(d, forKey: "settings") }
        if loginChanged { applyLogin() }
        if binTurnedOn { tidyOldFolders() }
    }

    private let tidyQueue = DispatchQueue(label: "handover.tidy", qos: .utility)

    /// 0.21: with the switch on, day folders (exactly yyyy-MM-dd) older than 30 days go to the Bin. Never deletes:
    /// if the Bin refuses, the folder stays and the reason is logged.
    func tidyOldFolders() {
        guard stored.binOldFolders else { return }
        let root = destination
        guard DayFolderCleanup.mayRun(inFolderNamed: root.lastPathComponent) else { return }   // only the "Hand Over" folder itself
        tidyQueue.async {
            let fm = FileManager.default
            let names = (try? fm.contentsOfDirectory(atPath: root.path)) ?? []
            for n in DayFolderCleanup.toMove(names: names, today: Date()) {
                let u = root.appendingPathComponent(n, isDirectory: true)
                var isDir: ObjCBool = false
                guard fm.fileExists(atPath: u.path, isDirectory: &isDir), isDir.boolValue,
                      (try? u.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) != true else { continue }
                do { try fm.trashItem(at: u, resultingItemURL: nil) }
                catch { NSLog("Hand Over: could not move folder %@ to the Bin, left alone: %@", n, error.localizedDescription) }
            }
        }
    }

    func applyLogin() {
        // 0.48.2: only a copy in an Applications folder (the Mac's or his own); a test copy must never put itself on (or take the real one off) the login list.
        let path = Bundle.main.bundlePath
        guard path.hasPrefix("/Applications/") || path.hasPrefix(NSHomeDirectoryForUser(NSUserName()).map { $0 + "/Applications/" } ?? "/Applications/") else { return }
        if settings.openAtLogin { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
    }

    func addRecent(_ items: [Received]) {
        let now = Date()
        recent = RecentItem.adding(items.map { r in
            if let u = r.url { return RecentItem(name: u.lastPathComponent, path: u.path, date: now) }
            let t = r.text ?? ""
            let one = t.replacingOccurrences(of: "\n", with: " ")
            return RecentItem(name: one.count > 48 ? String(one.prefix(48)) + "…" : one, path: "", date: now, text: t)
        }, to: recent)
        if let d = try? JSONEncoder().encode(recent) { defaults.set(d, forKey: "recent") }
    }

    /// Mac to iPhone: copies the files into the outbox in the iCloud container. Returns the names put there and any problems.
    func sendToPhone(_ urls: [URL]) async -> (sent: [String], problems: [String]) {
        guard let t = transport else { return ([], ["The outbox is not ready yet. Try again in a moment."]) }
        return await Task.detached {
            var sent: [String] = [], problems: [String] = []
            for u in urls {
                let scoped = u.startAccessingSecurityScopedResource()
                defer { if scoped { u.stopAccessingSecurityScopedResource() } }
                var isDir: ObjCBool = false
                guard FileManager.default.fileExists(atPath: u.path, isDirectory: &isDir), !isDir.boolValue else {
                    problems.append("\"\(u.lastPathComponent)\" is a folder or is missing, so it was not sent. Zip a folder first.")
                    continue
                }
                do { sent.append(try RetryPolicy.run { try t.putOutbox(from: u, name: u.lastPathComponent, progress: nil) }) }
                catch { problems.append(error.localizedDescription) }
            }
            return (sent, problems)
        }.value
    }
}

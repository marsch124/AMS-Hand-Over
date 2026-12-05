import SwiftUI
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

    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1" }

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
            let r = Receiver(transport: t, destination: { [weak self] in self?.destination ?? MacModel.defaultDestination })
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
        settings = s
        if let d = try? JSONEncoder().encode(s) { defaults.set(d, forKey: "settings") }
        if loginChanged { applyLogin() }
    }

    func applyLogin() {
        if settings.openAtLogin { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
    }

    func addRecent(_ items: [Received]) {
        let now = Date()
        recent = RecentItem.adding(items.map { RecentItem(name: $0.url.lastPathComponent, path: $0.url.path, date: now) }, to: recent)
        if let d = try? JSONEncoder().encode(recent) { defaults.set(d, forKey: "recent") }
    }
}

import Foundation
import Network

/// Why files are not moving on this device just now. Measured, never guessed from a setting (0.50):
/// 0.49 blamed Low Data Mode, but iCloud Drive does move files in that mode.
public enum ICloudPause: String, Equatable, Sendable {
    /// No network, or a network with no working internet behind it.
    case offline
    /// The internet answers, but iCloud has not taken this device's files yet.
    case stuck

    /// Rule: no internet wins over a slow iCloud; otherwise there is nothing to say.
    public static func from(connected: Bool, answers: Bool, stuck: Bool) -> ICloudPause? {
        !connected || !answers ? .offline : stuck ? .stuck : nil
    }
    /// The iPhone and iPad: a file counts as stuck when iCloud has not taken it a minute after Send.
    public static let phoneWait: TimeInterval = 60
    public static func phoneStuck(waitingSince: Date?, now: Date) -> Bool {
        waitingSince.map { now.timeIntervalSince($0) >= phoneWait } ?? false
    }
    /// The Mac: its small "I am here" file goes to iCloud every minute; three in a row not taken = stuck.
    /// Counted in tries, not time, so a night asleep is no false alarm.
    public static let macMisses = 3

    /// The short line in the app and in the Mac's menu.
    public var line: String {
        self == .offline ? "No internet: files wait here" : "iCloud is slow: files still wait here"
    }
    /// What to do about it, on the iPhone or iPad.
    public var phoneHelp: String {
        self == .offline ? "They go on their own when the internet is back." : "Keep Hand Over open until this line is gone."
    }
}

/// Watches this device's connection and keeps `pause` up to date. Use on the main thread.
public final class ConnectionWatch: ObservableObject, @unchecked Sendable {
    public static let shared = ConnectionWatch()
    @Published public private(set) var pause: ICloudPause?
    private let monitor = NWPathMonitor()
    private var started = false
    private var fixed = false
    private var connected = true
    private var answers = true
    private var stuck = false
    private var checking = false
    /// Counts the networks: an answer that belongs to an earlier one is thrown away.
    private var network = 0
    private var lastGood = Date.distantPast
    /// A good answer counts this long; a bad one is looked at again on every `check()`.
    private static let goodFor: TimeInterval = 300

    public func start() {
        guard !started else { return }
        started = true
        #if DEBUG
        // For looking only: -hoPause offline | stuck | none
        if let p = UserDefaults.standard.string(forKey: "hoPause") { fixed = true; pause = ICloudPause(rawValue: p); return }
        #endif
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            connected = path.status != .unsatisfied
            network += 1
            answers = true            // nothing known about this one yet
            lastGood = .distantPast   // another network: ask again
            checking = false
            update()
            check()
        }
        monitor.start(queue: .main)
    }

    /// What the app measured: iCloud has not taken this device's files.
    public func setStuck(_ now: Bool) { stuck = now; update() }

    /// Asks two Apple addresses whether the internet really answers. Says "no internet" only after two failed rounds.
    public func check() {
        guard started, !fixed, connected, !checking, Date().timeIntervalSince(lastGood) > Self.goodFor else { return }
        checking = true
        let asked = network
        Task { @MainActor in
            var ok = await Self.internetAnswers()
            if !ok { try? await Task.sleep(nanoseconds: 1_000_000_000); ok = await Self.internetAnswers() }
            guard asked == network else { return }
            checking = false
            answers = ok
            if ok { lastGood = Date() }
            update()
        }
    }

    private func update() {
        guard !fixed else { return }
        let now = ICloudPause.from(connected: connected, answers: answers, stuck: stuck)
        if pause != now { pause = now }
    }

    /// Both are https, so a hotel's sign-in page cannot answer in their place. One is enough:
    /// a blocker that stops the first must not look like "no internet".
    static func internetAnswers() async -> Bool {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 6
        c.timeoutIntervalForResource = 6
        let s = URLSession(configuration: c)
        defer { s.finishTasksAndInvalidate() }
        // Both at once, the first answer counts: the two rounds end within 13 seconds, inside the Share sheet's wait.
        return await withTaskGroup(of: Bool.self) { g in
            for a in ["https://captive.apple.com/hotspot-detect.html", "https://gateway.icloud.com"] {
                g.addTask { if let u = URL(string: a) { return (try? await s.data(from: u)) != nil } else { return false } }
            }
            for await ok in g where ok { g.cancelAll(); return true }
            return false
        }
    }
}

import Foundation
import Network

/// Why iCloud is not moving files on this device just now (0.49). Only this device's own connection:
/// it cannot know the other device's (that news would itself have to travel through iCloud).
public enum ICloudPause: String, Equatable, Sendable {
    /// Low Data Mode is on for the network in use: the system holds iCloud Drive back.
    case lowData
    case offline

    /// Rule: no connection wins over Low Data Mode; an ordinary connection is no pause.
    public static func from(connected: Bool, lowData: Bool) -> ICloudPause? {
        !connected ? .offline : lowData ? .lowData : nil
    }
    /// The short line in the app and in the Mac's menu.
    public var line: String {
        self == .lowData ? "iCloud is paused: Low Data Mode is on" : "iCloud is paused: no internet"
    }
    /// What to do about it, on the iPhone or iPad.
    public var phoneHelp: String {
        self == .lowData ? "Turn it off in Settings, under Wi-Fi or Mobile Data. Files go on their own after that." : "Files go on their own when the internet is back."
    }
    /// When it goes on, as the end of a sentence.
    public var until: String { self == .lowData ? "when Low Data Mode is off" : "when the internet is back" }
}

/// Watches this device's connection and keeps `pause` up to date. Use on the main thread.
public final class ConnectionWatch: ObservableObject, @unchecked Sendable {
    public static let shared = ConnectionWatch()
    @Published public private(set) var pause: ICloudPause?
    private let monitor = NWPathMonitor()
    private var started = false

    public func start() {
        guard !started else { return }
        started = true
        #if DEBUG
        // For looking only: -hoPause lowData | offline | none
        if let p = UserDefaults.standard.string(forKey: "hoPause") { pause = ICloudPause(rawValue: p); return }
        #endif
        monitor.pathUpdateHandler = { [weak self] path in
            let now = ICloudPause.from(connected: path.status != .unsatisfied, lowData: path.isConstrained)
            if self?.pause != now { self?.pause = now }
        }
        monitor.start(queue: .main)
    }
}

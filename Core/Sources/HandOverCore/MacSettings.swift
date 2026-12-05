import Foundation

public struct MacSettings: Codable, Equatable, Sendable {
    /// Where received files go. nil = ~/Downloads/Hand Over/
    public var destinationPath: String?
    /// Permission to reach a folder picked in the Settings panel (needed when the Mac app is sandboxed).
    public var destinationBookmark: Data?
    public var openAtLogin: Bool
    public init(destinationPath: String? = nil, destinationBookmark: Data? = nil, openAtLogin: Bool = true) {
        self.destinationPath = destinationPath; self.destinationBookmark = destinationBookmark; self.openAtLogin = openAtLogin
    }
    public static let fresh = MacSettings()
}

public struct RecentItem: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID = UUID()
    public var name: String
    public var path: String
    public var date: Date
    public init(name: String, path: String, date: Date) { self.name = name; self.path = path; self.date = date }

    /// The last five, newest first.
    public static func adding(_ new: [RecentItem], to old: [RecentItem]) -> [RecentItem] {
        Array((new.reversed() + old).prefix(5))
    }
}

import Foundation

/// 0.55: the four arrival sounds to choose from (0.54 had Hero only). The raw value is the Mac's own system sound.
public enum ArrivalSound: String, Codable, CaseIterable, Sendable {
    case hero = "Hero", glass = "Glass", submarine = "Submarine", funk = "Funk"
}

/// 0.54: the arrival sound is heard across the room: full volume, struck once or twice.
public enum ArrivalRing {
    public static let volume: Float = 1
    /// Seconds from one strike to the next: all four have faded by 0.6 s.
    public static let gap = 1.1
    /// Seconds one arrival rings.
    public static func length(twice: Bool) -> Double { gap * (twice ? 2 : 1) }
    /// Files that land while it still rings do not start it again on top of itself.
    public static func mayStart(last: Date?, now: Date, length: Double) -> Bool {
        guard let last else { return true }
        let passed = now.timeIntervalSince(last)
        return passed < 0 || passed >= length
    }
}

public struct MacSettings: Codable, Equatable, Sendable {
    /// Where received files go. nil = ~/Downloads/Hand Over/
    public var destinationPath: String?
    /// Permission to reach a folder picked in the Settings panel (needed when the Mac app is sandboxed).
    public var destinationBookmark: Data?
    public var openAtLogin: Bool
    /// A clear sound when something arrives (on by default).
    public var soundOnArrival: Bool
    /// Which sound, and whether it plays twice (0.55; Hero twice = what 0.54 played).
    public var arrivalSound: ArrivalSound
    public var arrivalTwice: Bool
    /// An arriving picture goes onto the clipboard at once (on by default, 0.21).
    public var pictureToClipboard: Bool
    /// Day folders older than 30 days go to the Bin (off by default, 0.21).
    public var binOldFolders: Bool
    /// Large pictures in the menu bar menu (48 pt; off = the small ones from before 0.38). On by default, 0.39.
    public var largeMenuPictures: Bool
    public init(destinationPath: String? = nil, destinationBookmark: Data? = nil, openAtLogin: Bool = true, soundOnArrival: Bool = true,
                pictureToClipboard: Bool = true, binOldFolders: Bool = false, largeMenuPictures: Bool = true,
                arrivalSound: ArrivalSound = .hero, arrivalTwice: Bool = true) {
        self.arrivalSound = arrivalSound; self.arrivalTwice = arrivalTwice
        self.largeMenuPictures = largeMenuPictures
        self.destinationPath = destinationPath; self.destinationBookmark = destinationBookmark; self.openAtLogin = openAtLogin
        self.soundOnArrival = soundOnArrival; self.pictureToClipboard = pictureToClipboard; self.binOldFolders = binOldFolders
    }
    // Settings saved by 0.1 have no sound switch: it reads as on.
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        destinationPath = try c.decodeIfPresent(String.self, forKey: .destinationPath)
        destinationBookmark = try c.decodeIfPresent(Data.self, forKey: .destinationBookmark)
        openAtLogin = try c.decodeIfPresent(Bool.self, forKey: .openAtLogin) ?? true
        soundOnArrival = try c.decodeIfPresent(Bool.self, forKey: .soundOnArrival) ?? true
        // A sound this version does not know reads as Hero; the other settings stay.
        arrivalSound = (try? c.decodeIfPresent(String.self, forKey: .arrivalSound)).flatMap { ArrivalSound(rawValue: $0) } ?? .hero
        arrivalTwice = try c.decodeIfPresent(Bool.self, forKey: .arrivalTwice) ?? true
        pictureToClipboard = try c.decodeIfPresent(Bool.self, forKey: .pictureToClipboard) ?? true
        binOldFolders = try c.decodeIfPresent(Bool.self, forKey: .binOldFolders) ?? false
        largeMenuPictures = try c.decodeIfPresent(Bool.self, forKey: .largeMenuPictures) ?? true
    }
    public static let fresh = MacSettings()
}

public struct RecentItem: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID = UUID()
    public var name: String
    public var path: String
    public var date: Date
    /// For text and links that went to the clipboard: the text (click it in the menu to copy again).
    public var text: String?
    public init(name: String, path: String, date: Date, text: String? = nil) { self.name = name; self.path = path; self.date = date; self.text = text }

    /// The last five, newest first.
    public static func adding(_ new: [RecentItem], to old: [RecentItem]) -> [RecentItem] {
        Array((new.reversed() + old).prefix(5))
    }
}

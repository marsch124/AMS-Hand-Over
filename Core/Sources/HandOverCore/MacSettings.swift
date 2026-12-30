import Foundation
import NaturalLanguage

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

/// 0.58: what arrived, for the spoken text: each has its own.
public enum ArrivalKind: String, CaseIterable, Sendable {
    case picture, file, link
    /// Said when the field is empty.
    public var standard: String {
        switch self { case .picture: "A picture has arrived"; case .file: "A file has arrived"; case .link: "A link or text has arrived" }
    }
    /// The kinds among things that arrived together, each once: pictures, then files, then links and texts.
    public static func of(_ items: [Received]) -> [ArrivalKind] {
        let kinds = Set(items.map { i -> ArrivalKind in
            switch i.kind {
            case .screenshot: .picture
            case .text, .link: .link
            case .file: PictureItem.isPicture(name: i.shownName) ? .picture : .file
            }
        })
        return allCases.filter { kinds.contains($0) }
    }
}

/// 0.58: how fast the words are said.
public enum ArrivalPace: String, Codable, CaseIterable, Sendable {
    case slow = "Slow", normal = "Normal", fast = "Fast"
    /// AVFoundation's scale from 0 to 1; its own normal is 0.5.
    public var rate: Float { switch self { case .slow: 0.42; case .normal: 0.5; case .fast: 0.57 } }
}

/// 0.57: words the Mac says when something arrives, in place of a sound.
public enum ArrivalWords {
    public static let limit = 100
    /// Seconds of quiet before the words are said the second time.
    public static let pause = 0.6
    /// Files that land while the words are still being said do not start them again (never held back longer than this).
    public static let longest = 30.0

    /// What is really said: one line, no longer than the limit, the kind's standard words when nothing is written.
    public static func said(_ text: String, _ kind: ArrivalKind) -> String {
        let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return line.isEmpty ? kind.standard : String(line.prefix(limit))
    }

    /// The voice's language, from the app's three. nil = the Mac's own voice: the words do not tell clearly enough.
    public static func language(_ text: String) -> String? {
        let r = NLLanguageRecognizer()
        r.languageConstraints = [.english, .german, .swedish]
        r.processString(text)
        guard let best = r.languageHypotheses(withMaximum: 1).first, best.value >= 0.6 else { return nil }
        return best.key.rawValue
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
    /// 0.57: the Mac says `arrivalWords` in place of the sound. The chosen sound is kept.
    public var arrivalSpeaks: Bool
    public var arrivalWords: String
    /// 0.58: `arrivalWords` is the text for a picture; a file, and a link or text, have their own.
    public var arrivalWordsFile: String
    public var arrivalWordsLink: String
    /// The chosen voice's identifier; nil = a voice that fits the language of the words.
    public var arrivalVoice: String?
    public var arrivalPace: ArrivalPace
    public func words(_ kind: ArrivalKind) -> String {
        switch kind { case .picture: arrivalWords; case .file: arrivalWordsFile; case .link: arrivalWordsLink }
    }
    /// An arriving picture goes onto the clipboard at once (on by default, 0.21).
    public var pictureToClipboard: Bool
    /// Day folders older than 30 days go to the Bin (off by default, 0.21).
    public var binOldFolders: Bool
    /// Large pictures in the menu bar menu (48 pt; off = the small ones from before 0.38). On by default, 0.39.
    public var largeMenuPictures: Bool
    public init(destinationPath: String? = nil, destinationBookmark: Data? = nil, openAtLogin: Bool = true, soundOnArrival: Bool = true,
                pictureToClipboard: Bool = true, binOldFolders: Bool = false, largeMenuPictures: Bool = true,
                arrivalSound: ArrivalSound = .hero, arrivalTwice: Bool = true, arrivalSpeaks: Bool = false, arrivalWords: String = "",
                arrivalWordsFile: String = "", arrivalWordsLink: String = "", arrivalVoice: String? = nil, arrivalPace: ArrivalPace = .normal) {
        self.arrivalWordsFile = arrivalWordsFile; self.arrivalWordsLink = arrivalWordsLink; self.arrivalVoice = arrivalVoice; self.arrivalPace = arrivalPace
        self.arrivalSpeaks = arrivalSpeaks; self.arrivalWords = arrivalWords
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
        arrivalSpeaks = try c.decodeIfPresent(Bool.self, forKey: .arrivalSpeaks) ?? false
        arrivalWords = try c.decodeIfPresent(String.self, forKey: .arrivalWords) ?? ""
        // 0.57 had one text for everything: it stays the text for everything.
        arrivalWordsFile = try c.decodeIfPresent(String.self, forKey: .arrivalWordsFile) ?? arrivalWords
        arrivalWordsLink = try c.decodeIfPresent(String.self, forKey: .arrivalWordsLink) ?? arrivalWords
        arrivalVoice = try c.decodeIfPresent(String.self, forKey: .arrivalVoice)
        arrivalPace = (try? c.decodeIfPresent(String.self, forKey: .arrivalPace)).flatMap { ArrivalPace(rawValue: $0) } ?? .normal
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

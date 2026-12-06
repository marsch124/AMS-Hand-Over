import Foundation

/// The rule for equal names: never overwrite, add " 2", " 3" before the extension.
public enum NameClash {
    /// "Report.pdf" becomes "Report 2.pdf", then "Report 3.pdf" ... The first free name wins.
    public static func unique(_ name: String, taken: (String) -> Bool) -> String {
        if !taken(name) { return name }
        let ns = name as NSString
        let ext = ns.pathExtension
        let stem = ext.isEmpty ? name : ns.deletingPathExtension
        var n = 2
        while true {
            let candidate = ext.isEmpty ? "\(stem) \(n)" : "\(stem) \(n).\(ext)"
            if !taken(candidate) { return candidate }
            n += 1
        }
    }
}

/// What the Mac writes next to a file when it has taken it.
public struct Receipt: Codable, Equatable, Sendable {
    /// The name the phone gave the file in the inbox.
    public var name: String
    /// The name the file has on the Mac now (may differ: " 2", " 3").
    public var savedAs: String
    public var receivedAt: Date
    public init(name: String, savedAs: String, receivedAt: Date) {
        self.name = name; self.savedAs = savedAs; self.receivedAt = receivedAt
    }
    public static let suffix = ".receipt"
    public static func fileName(for inboxName: String) -> String { inboxName + suffix }
}

/// Plain-words errors for the phone.
public enum HandOverError: LocalizedError, Equatable {
    case iCloudUnavailable
    case unreadable(String)
    case copyFailed(String)
    case notVerified(String)

    public var errorDescription: String? {
        switch self {
        case .iCloudUnavailable:
            return "iCloud Drive is not available. Sign in to iCloud and switch on iCloud Drive for AMS Hand Over in Settings, then try again."
        case .unreadable(let n):
            return "\"\(n)\" could not be opened, so it was not sent. The file is still where it was."
        case .copyFailed(let n):
            return "\"\(n)\" could not be copied into the outbox. Check that the phone has free space, then try again. The file is still where it was."
        case .notVerified(let n):
            return "\"\(n)\" was copied but the copy did not match the original, so it was not sent. The file is still where it was."
        }
    }
}

/// Files the Mac sends to the iPhone with this name prefix are saved into the iPhone Photos library.
public enum ToPhotos {
    public static let toPhotosPrefix = "ToPhotos-"
    public static var prefix: String { toPhotosPrefix }
    public static func hasPrefix(_ name: String) -> Bool { name.hasPrefix(prefix) && name.count > prefix.count }
    /// "ToPhotos-Beach.png" becomes "Beach.png"; other names stay as they are.
    public static func stripped(_ name: String) -> String { hasPrefix(name) ? String(name.dropFirst(prefix.count)) : name }
}

import Foundation

/// Every write, move and removal in the iCloud folder goes through here (0.22).
/// Apple's rule: changes in an iCloud folder must be "coordinated", which tells iCloud at once that something changed.
/// Before 0.22 the iPhone wrote plain files, and iCloud only noticed them on its next look round —
/// a screenshot could wait 30 minutes or more on the iPhone. Coordination costs nothing on a plain local folder.
public enum CoordinatedFiles {
    public static func write(_ data: Data, to url: URL) throws {
        var coordError: NSError?
        var writeError: Error?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &coordError) { u in
            do { try data.write(to: u, options: .atomic) } catch { writeError = error }
        }
        if let e = coordError ?? writeError { throw e }
    }

    /// Moves a finished file into place; the target name must be free (the move fails otherwise).
    public static func move(_ source: URL, to target: URL) throws {
        var coordError: NSError?
        var moveError: Error?
        NSFileCoordinator().coordinate(writingItemAt: source, options: .forMoving, writingItemAt: target, options: .forReplacing, error: &coordError) { s, t in
            do { try FileManager.default.moveItem(at: s, to: t) } catch { moveError = error }
        }
        if let e = coordError ?? moveError { throw e }
    }

    public static func remove(_ url: URL) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        var coordError: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forDeleting, error: &coordError) { u in
            try? FileManager.default.removeItem(at: u)
        }
    }

    /// iCloud has the whole file (it has left this device). Only for files in the iCloud folder:
    /// a file iCloud has not registered yet, or a gone file, counts as not uploaded.
    public static func isUploaded(_ url: URL) -> Bool {
        var u = url
        u.removeCachedResourceValue(forKey: .ubiquitousItemIsUploadedKey)
        u.removeCachedResourceValue(forKey: .isUbiquitousItemKey)
        guard let v = try? u.resourceValues(forKeys: [.ubiquitousItemIsUploadedKey, .isUbiquitousItemKey]),
              v.isUbiquitousItem == true else { return false }
        return v.ubiquitousItemIsUploaded ?? false
    }
}

/// What the share screen says once a send has left the phone (0.22).
public enum UploadNote {
    /// The longest the share screen waits for iCloud before it closes anyway.
    public static let maxWait: TimeInterval = 20
    /// The longest wait for this connection (0.49): short without internet; in Low Data Mode a small file may still slip through.
    public static func wait(_ pause: ICloudPause?) -> TimeInterval {
        switch pause { case nil: return maxWait; case .lowData: return 8; case .offline: return 3 }
    }
    /// How long the last note stays: longer when it has a reason to read.
    public static func showSeconds(paused: Bool) -> TimeInterval { paused ? 5 : 2 }
    public static func line(uploaded: Bool, target: String, pause: ICloudPause? = nil) -> String {
        // Several places (0.37), e.g. "iPad and Mac": "the iPad and the Mac take".
        let places = target.components(separatedBy: " and ")
        let who = places.map { "the \($0)" }.joined(separator: " and ")
        let many = places.count > 1
        if !uploaded, let pause {
            return "\(pause.line). It is safe on this \(DeviceKind.current) and goes on its own \(pause.until)."
        }
        return uploaded
            ? "It is in iCloud now; \(who) \(many ? "take" : "takes") it within seconds when \(many ? "they are" : "it is") awake."
            : "iCloud is slow just now. It is safe on this \(DeviceKind.current) and goes on its own; it shows as Waiting in the app until \(who) \(many ? "have" : "has") it."
    }
}

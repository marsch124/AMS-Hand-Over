import Foundation
import UIKit
import BackgroundTasks
import UserNotifications
import HandOverCore

/// A notice when something from the Mac (or the other device) has arrived while the app was closed.
/// The phone's own background refresh looks at iCloud now and then; the iPhone decides when. No push service.
enum ArrivalNotifier {
    static let taskID = "com.schabbauer.AMSHandOver.refresh"
    static let switchKey = "handover.notify"
    private static let announcedKey = "handover.announced"

    /// The switch in Settings; on by default.
    static var enabled: Bool {
        get { UserDefaults.standard.object(forKey: switchKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: switchKey) }
    }

    /// Called once at app start, before the app has finished launching.
    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskID, using: nil) { task in
            guard let task = task as? BGAppRefreshTask else { return }
            schedule()   // always plan the next look first
            guard enabled else { task.setTaskCompleted(success: true); return }
            let work = Task {
                await check()
                task.setTaskCompleted(success: !Task.isCancelled)
            }
            task.expirationHandler = { work.cancel() }
        }
    }

    /// Plans the next look (the system chooses the real time; 15 minutes at the earliest).
    static func schedule() {
        guard enabled else { BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: taskID); return }
        let req = BGAppRefreshTaskRequest(identifier: taskID)
        req.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(req)
    }

    /// Asks the system's permission the first time (the answer is remembered by the system).
    static func askIfNeeded() async {
        guard enabled else { return }
        let c = UNUserNotificationCenter.current()
        if await c.notificationSettings().authorizationStatus == .notDetermined {
            _ = try? await c.requestAuthorization(options: [.alert, .sound])
        }
    }

    static func isDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    /// Looks at the iCloud outbox (from the Mac) and this device's channel folder; posts ONE notice for names not announced yet.
    static func check() async {
        guard enabled else { return }
        #if HANDOVER_LOCAL
        let local: URL? = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("HandOverLocal")
        #else
        let local: URL? = nil
        #endif
        guard !Task.isCancelled, let t = try? await TransportFactory.make(fallbackLocal: local) else { return }
        guard !Task.isCancelled else { return }
        let me = await MainActor.run { PhoneModel.deviceID }
        let kind = DeviceKind.current, them = DeviceKind.other(of: kind)
        let mine = DeviceChannel.transport(root: t.root, isICloud: t.isICloud, to: kind)
        let announced = Set(UserDefaults.standard.stringArray(forKey: announcedKey) ?? [])

        // From the Mac: names this device has not taken (no taken-mark with the same size).
        var macNames: [String] = []
        for e in (try? t.listOutbox()) ?? [] {
            switch InboxRules.readiness(e) {
            case .ignore: continue
            case .notReady:
                t.startDownloadOutbox(e)
                if t.takenBy(e)[me] == nil { macNames.append(e.name) }
            case .ready:
                let size = Int64((try? e.url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
                if t.takenBy(e)[me] != size { macNames.append(e.name) }
            }
        }
        // From the other device: everything ready or on its way in this device's inbox.
        var otherNames: [String] = []
        for e in (try? mine.list()) ?? [] where InboxRules.readiness(e) != .ignore { otherNames.append(e.name) }

        // Keys keep the two lists apart (the same name may come from both).
        let macKeyed = macNames.map { "Mac/" + $0 }, otherKeyed = otherNames.map { "\(them)/" + $0 }
        let fresh = Set(ArrivalNotice.newNames(current: macKeyed + otherKeyed, announced: announced))
        let newMac = macNames.filter { fresh.contains("Mac/" + $0) }.sorted()
        let newOther = otherNames.filter { fresh.contains("\(them)/" + $0) }.sorted()
        guard !Task.isCancelled else { return }
        // Names count as announced only after a notice was really posted (below); until then they stay new.
        // Remember only what is still listed, so a later file with the same name is announced again.
        let stillListed = announced.intersection(macKeyed + otherKeyed)
        guard let text = ArrivalNotice.message(groups: [("Mac", newMac), (them, newOther)]) else {
            UserDefaults.standard.set(Array(stillListed), forKey: announcedKey)
            return
        }

        let c = UNUserNotificationCenter.current()
        let status = await c.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional, !Task.isCancelled else {
            UserDefaults.standard.set(Array(stillListed), forKey: announcedKey)   // nothing posted: the new names stay unannounced
            return
        }
        let content = UNMutableNotificationContent()
        content.title = text
        content.body = "Open Hand Over to get it."
        content.sound = .default
        let posted = (try? await c.add(UNNotificationRequest(identifier: "handover.arrival", content: content, trigger: nil))) != nil
        UserDefaults.standard.set(Array(posted ? stillListed.union(fresh) : stillListed), forKey: announcedKey)
    }

    /// Everything listed now counts as announced when the app takes it; clears shown notices.
    static func clearShown() {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }
}

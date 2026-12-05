import AppKit
import SwiftUI
import UserNotifications
import HandOverCore

@main
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate, NSMenuDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    private let model = MacModel.shared
    private var item: NSStatusItem!
    private var watcher: InboxWatcher?
    private var receiver: Receiver?
    private let queue = DispatchQueue(label: "handover.scan")
    private var scanning = false, again = false

    func applicationDidFinishLaunching(_ note: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "tray.and.arrow.down", accessibilityDescription: "AMS Hand Over")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu

        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.setNotificationCategories([UNNotificationCategory(identifier: "received",
            actions: [UNNotificationAction(identifier: "show", title: "Show in Finder", options: [.foreground])],
            intentIdentifiers: [])])
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        if UserDefaults.standard.object(forKey: "settings") == nil { model.save(model.settings); model.applyLogin() }

        Task { @MainActor in
            guard let r = await model.start(), let t = model.transport else { return }
            receiver = r
            watcher = InboxWatcher(inbox: t.inbox, iCloud: t.isICloud) { [weak self] in self?.scan() }
            scan()
        }
    }

    // MARK: Scanning

    private func scan() {
        DispatchQueue.main.async {
            guard let receiver = self.receiver else { return }
            if self.scanning { self.again = true; return }
            self.scanning = true
            self.queue.async {
                let result = receiver.scan()
                DispatchQueue.main.async {
                    self.scanning = false
                    if !result.received.isEmpty { self.model.addRecent(result.received); self.notify(result.received) }
                    self.model.problem = result.errors.first
                    if self.again { self.again = false; self.scan() }
                }
            }
        }
    }

    private func notify(_ items: [Received]) {
        let c = UNMutableNotificationContent()
        c.title = "AMS Hand Over"
        c.body = items.count == 1 ? "Received 1 file" : "Received \(items.count) files"
        if items.count == 1 { c.subtitle = items[0].url.lastPathComponent }
        c.categoryIdentifier = "received"
        c.userInfo = ["paths": items.map { $0.url.path }]
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        let paths = response.notification.request.content.userInfo["paths"] as? [String] ?? []
        NSWorkspace.shared.activateFileViewerSelecting(paths.map { URL(fileURLWithPath: $0) })
        done()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent n: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner, .sound])
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if let p = model.problem {
            let m = NSMenuItem(title: p, action: nil, keyEquivalent: "")
            m.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: nil)
            m.isEnabled = false
            menu.addItem(m)
            menu.addItem(.separator())
        }
        let head = NSMenuItem(title: "Last received", action: nil, keyEquivalent: "")
        head.isEnabled = false
        menu.addItem(head)
        if model.recent.isEmpty {
            let m = NSMenuItem(title: "Nothing yet", action: nil, keyEquivalent: ""); m.isEnabled = false
            menu.addItem(m)
        }
        for r in model.recent {
            let m = NSMenuItem(title: r.name, action: #selector(reveal(_:)), keyEquivalent: "")
            m.target = self; m.representedObject = r.path
            menu.addItem(m)
        }
        menu.addItem(.separator())
        let open = NSMenuItem(title: "Open folder", action: #selector(openFolder), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        menu.addItem(.separator())
        let s = NSMenuItem(title: "Settings…", action: #selector(settings), keyEquivalent: ",")
        s.target = self
        menu.addItem(s)
        let q = NSMenuItem(title: "Quit AMS Hand Over", action: #selector(quit), keyEquivalent: "q")
        q.target = self
        menu.addItem(q)
    }

    @objc private func reveal(_ s: NSMenuItem) {
        guard let p = s.representedObject as? String else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: p)])
    }

    @objc private func openFolder() {
        let d = model.destination
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        NSWorkspace.shared.open(d)
    }

    @objc private func settings() { SettingsWindowController.show(model: model) }
    @objc private func quit() { NSApp.terminate(nil) }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindowController.show(model: model)
        return true
    }
}

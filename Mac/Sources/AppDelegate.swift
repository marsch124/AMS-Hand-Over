import AppKit
import SwiftUI
import UserNotifications
import HandOverCore
import QuickMarkCore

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
    private let quickMark = QuickMarkController()
    private var item: NSStatusItem!
    private var watcher: InboxWatcher?
    private var receiver: Receiver?
    private let queue = DispatchQueue(label: "handover.scan")
    private var scanning = false, again = false
    private var beat: Timer?
    /// A capture link has arrived (set for good: only the welcome window, half a second after the start, asks).
    private var startedByLink = false

    func applicationDidFinishLaunching(_ note: Notification) {
        #if DEBUG
        if CommandLine.arguments.contains("-qmHitCheck") { CaptureController.hitCheck(); return }
        #endif
        quickMark.start()
        #if DEBUG
        if CommandLine.arguments.contains("-qmDark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
        if CommandLine.arguments.contains("-qmLight") { NSApp.appearance = NSAppearance(named: .aqua) }
        if let i = CommandLine.arguments.firstIndex(of: "-qmOpenPicture"), i + 1 < CommandLine.arguments.count {
            let url = URL(fileURLWithPath: CommandLine.arguments[i + 1])
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.quickMark.openPicture(url) }
            // Picture mode: -qmTool:text picks a tool, so each tool's row of the bar can be photographed.
            // -qmTip:send shows the explaining label of one bar symbol, as if the pointer were on it.
            if let id = CommandLine.arguments.first(where: { $0.hasPrefix("-qmTip:") }).map({ String($0.dropFirst(7)) }) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { HoverCatcher.debugShow(id) }
            }
            // -qmDemoMarks: invented marks on the picture, for the guide pictures.
            if CommandLine.arguments.contains("-qmDemoMarks") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    guard let st = self.quickMark.editor?.state else { return }
                    let red = MarkColour.red.ns, orange = MarkColour.orange.ns, blue = MarkColour.blue.ns, pink = NSColor(srgbRed: 0.88, green: 0.22, blue: 0.50, alpha: 1)
                    st.marks = [
                        Mark(kind: .arrow(CGPoint(x: 120, y: 330), CGPoint(x: 260, y: 150), bend: 0.12), colour: red, width: 4),
                        Mark(kind: .rect(CGRect(x: 300, y: 110, width: 330, height: 150), filled: false, rounded: true), colour: orange, width: 4),
                        Mark(kind: .counter(centre: CGPoint(x: 680, y: 140), label: "1", radius: 14), colour: pink, width: 4),
                        Mark(kind: .counter(centre: CGPoint(x: 680, y: 200), label: "2", radius: 14), colour: pink, width: 4),
                        Mark(kind: .text(origin: CGPoint(x: 300, y: 300), "Check this total", size: 26, bold: true, box: true), colour: blue, width: 4),
                    ]
                    if CommandLine.arguments.contains("-qmSelectFirst") { st.select(.select); st.selection = st.marks[1].id }
                }
            }
            if CommandLine.arguments.contains("-qmKeysOff") { UserDefaults.standard.set(false, forKey: AppSettings.barKeysKey) }
            if CommandLine.arguments.contains("-qmKeysOn") { UserDefaults.standard.set(true, forKey: AppSettings.barKeysKey) }
            if CommandLine.arguments.contains("-qmBeautifyOn") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { self.quickMark.editor?.state.beautify = true }
            }
            if let t = CommandLine.arguments.first(where: { $0.hasPrefix("-qmTool:") }).flatMap({ Tool(rawValue: String($0.dropFirst(8))) }) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { self.quickMark.editor?.state.select(t) }
            }
        }
        #endif
        QuickMarkController.sendHook = { [weak self] url in self?.sendToPhone([url]) }
        // \u{2318}, : with a picture open, Settings opens on the Quick Mark page in front of it; closing it gives the keys back to the picture.
        QuickMarkController.settingsHook = { [weak self] in
            guard let self else { return }
            if let e = self.quickMark.editor {
                SettingsWindowController.show(model: self.model, page: .mark, inFront: true) { [weak e] in
                    guard let e, e.window.isVisible else { return }
                    NSApp.activate(ignoringOtherApps: true)
                    e.window.makeKeyAndOrderFront(nil); e.window.makeFirstResponder(e.canvas)
                }
            } else {
                SettingsWindowController.show(model: self.model)
            }
        }
        let placeKey = "NSStatusItem Preferred Position handOver"
        if UserDefaults.standard.object(forKey: placeKey) == nil { UserDefaults.standard.set(190.0, forKey: placeKey) }
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.autosaveName = "handOver"
        setBarImage(arrived: false)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        if let b = item.button {
            let drop = DropView(frame: b.bounds)
            drop.autoresizingMask = [.width, .height]
            drop.onDrop = { [weak self] urls in self?.sendToPhone(urls) }
            drop.onClick = { [weak b] in b?.performClick(nil) }
            b.addSubview(drop)
        }

        // Once per version the welcome window opens, so the app is never an invisible icon.
        let seenKey = "welcomeShownVersion"
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        if UserDefaults.standard.string(forKey: seenKey) != ver {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                // Started by a link (Launch Mate's "Capture area"): the welcome window waits for the next ordinary start,
                // so it cannot cover the capture.
                guard let self, !self.startedByLink else { return }
                UserDefaults.standard.set(ver, forKey: seenKey)
                SettingsWindowController.show(model: self.model, page: .start)
            }
        }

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
            beatOnce()
            beat = Timer.scheduledTimer(withTimeInterval: Heartbeat.interval, repeats: true) { [weak self] _ in self?.beatOnce() }
        }
    }

    /// The heartbeat: lets the phone show "Mac last seen 2 min ago".
    private func beatOnce() {
        guard let t = model.transport else { return }
        queue.async { t.writeHeartbeat(Date()) }
    }

    // MARK: Mac to iPhone

    /// Files opened with the app (Open With, or AMS Quick Mark handing a picture over) go to the iPhone.
    /// Files dropped on the app go to the iPhone; a link from AMS Launch Mate (amshandover://capture/area) starts a capture.
    func application(_ application: NSApplication, open urls: [URL]) {
        let files = urls.filter { $0.isFileURL }
        if !files.isEmpty { sendToPhone(files) }
        guard let link = urls.lazy.compactMap(HandOverLink.parse).first else { return }
        if case .capture = link { startedByLink = true }
        // A moment first: the app may only just have started, and the bar that sent the link must be off the screen.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self else { return }
            switch link {
            case .capture(let a): self.quickMark.run(a)
            case .open: SettingsWindowController.show(model: self.model)
            }
        }
    }

    private func sendToPhone(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        Task { @MainActor in
            if model.transport == nil { _ = await model.start() }
            let r = await model.sendToPhone(urls)
            if let p = r.problems.first { model.problem = p }
            if !r.sent.isEmpty {
                post(title: "Sent to your iPhone", body: r.sent.count == 1 ? r.sent[0] : "\(r.sent.count) files", paths: [])
            }
        }
    }

    @objc private func chooseForPhone() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true; panel.canChooseDirectories = false; panel.allowsMultipleSelection = true
        panel.prompt = "Send"
        panel.message = "Choose files to send to your iPhone."
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return }
        sendToPhone(panel.urls)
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
                    if !result.received.isEmpty { self.model.addRecent(result.received); self.notify(result.received); self.playArrival(); self.setBarImage(arrived: true) }
                    self.model.problem = result.errors.first
                    if self.again { self.again = false; self.scan() }
                }
            }
        }
    }

    /// A quiet sound on arrival (a setting, on by default).
    private func playArrival() {
        guard model.settings.soundOnArrival, let s = NSSound(named: "Tink") else { return }
        s.volume = 0.35
        s.play()
    }

    private func notify(_ items: [Received]) {
        let files = items.filter { $0.url != nil }
        let texts = items.filter { $0.url == nil }
        var parts: [String] = []
        if !files.isEmpty { parts.append(files.count == 1 ? "Received 1 file" : "Received \(files.count) files") }
        if !texts.isEmpty { parts.append(texts.count == 1 ? "Copied to the clipboard" : "Copied the last of \(texts.count) texts to the clipboard") }
        let sub = items.count == 1 ? (files.first?.url?.lastPathComponent ?? String((texts.first?.text ?? "").prefix(80))) : nil
        post(title: "AMS Hand Over", body: parts.joined(separator: " · "), subtitle: sub, paths: files.compactMap { $0.url?.path })
    }

    private func post(title: String, body: String, subtitle: String? = nil, paths: [String]) {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        if let subtitle { c.subtitle = subtitle }
        if !paths.isEmpty { c.categoryIdentifier = "received"; c.userInfo = ["paths": paths] }
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        let paths = response.notification.request.content.userInfo["paths"] as? [String] ?? []
        NSWorkspace.shared.activateFileViewerSelecting(paths.map { URL(fileURLWithPath: $0) })
        done()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent n: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner])
    }

    // MARK: Menu

    /// The menu bar sign: pen in a tray. From an arrival until the menu is opened the tray is green;
    /// the pen keeps its normal colour (0.13; 0.11 turned the whole sign green, 0.10 had a dot).
    private func setBarImage(arrived: Bool) {
        guard let base = NSImage(named: "TrayPen") else { return }
        let tray = NSImage(named: "Tray")
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return true }
            func paint(_ image: NSImage?, _ colour: NSColor) {
                guard let cg = image?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
                ctx.saveGState(); ctx.clip(to: rect, mask: cg); colour.setFill(); rect.fill(); ctx.restoreGState()
            }
            paint(base, NSColor.labelColor)
            if arrived { paint(tray, NSColor.systemGreen) }
            return true
        }
        img.isTemplate = false
        img.accessibilityDescription = "AMS Hand Over Mac"
        item.button?.image = img
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        setBarImage(arrived: false)
        menu.removeAllItems()
        if let p = model.problem {
            let m = NSMenuItem(title: p, action: nil, keyEquivalent: "")
            m.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: nil)
            m.isEnabled = false
            menu.addItem(m)
            menu.addItem(.separator())
        }
        quickMark.addMenuItems(to: menu)
        menu.addItem(.separator())
        let head = NSMenuItem(title: "Last received", action: nil, keyEquivalent: "")
        head.isEnabled = false
        menu.addItem(head)
        if model.recent.isEmpty {
            let m = NSMenuItem(title: "Nothing yet", action: nil, keyEquivalent: ""); m.isEnabled = false
            menu.addItem(m)
        }
        for r in model.recent {
            if let t = r.text {
                let m = NSMenuItem(title: r.name, action: #selector(copyAgain(_:)), keyEquivalent: "")
                m.target = self; m.representedObject = t
                m.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "Copy again")
                m.toolTip = "Click to copy again"
                menu.addItem(m)
            } else {
                let m = NSMenuItem(title: r.name, action: #selector(reveal(_:)), keyEquivalent: "")
                m.target = self; m.representedObject = r.path
                menu.addItem(m)
            }
        }
        menu.addItem(.separator())
        let toPhone = NSMenuItem(title: "Send to iPhone…", action: #selector(chooseForPhone), keyEquivalent: "")
        toPhone.target = self
        toPhone.image = NSImage(systemSymbolName: "iphone.and.arrow.forward", accessibilityDescription: nil)
        menu.addItem(toPhone)
        let open = NSMenuItem(title: "Open folder", action: #selector(openFolder), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        menu.addItem(.separator())
        let s = NSMenuItem(title: "Settings…", action: #selector(settings), keyEquivalent: ",")
        s.target = self
        menu.addItem(s)
        let q = NSMenuItem(title: "Quit AMS Hand Over Mac", action: #selector(quit), keyEquivalent: "q")
        q.target = self
        menu.addItem(q)
    }

    @objc private func copyAgain(_ s: NSMenuItem) {
        guard let t = s.representedObject as? String else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(t, forType: .string)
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

/// Sits over the menu bar icon: files dropped on it go to the iPhone; a click opens the menu.
final class DropView: NSView {
    var onDrop: (([URL]) -> Void)?
    var onClick: (() -> Void)?

    override init(frame: NSRect) { super.init(frame: frame); registerForDraggedTypes([.fileURL]) }
    required init?(coder: NSCoder) { fatalError() }

    private func urls(_ s: NSDraggingInfo) -> [URL] {
        (s.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
    }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { urls(sender).isEmpty ? [] : .copy }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let u = urls(sender)
        guard !u.isEmpty else { return false }
        onDrop?(u)
        return true
    }
    override func mouseDown(with event: NSEvent) { onClick?() }
}

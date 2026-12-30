import AppKit
import AVFoundation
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
    private var tidyTimer: Timer?
    /// A capture link has arrived (set for good: only the welcome window, half a second after the start, asks).
    private var startedByLink = false

    func applicationDidFinishLaunching(_ note: Notification) {
        #if DEBUG
        if CommandLine.arguments.contains("-qmHitCheck") { CaptureController.hitCheck(); return }
        if CommandLine.arguments.contains("-uiTestGuide") {
            // Screen test: only Settings on How it works; no capture keys, no menu bar symbol.
            SettingsWindowController.show(model: model, page: .guide); return
        }
        if let i = CommandLine.arguments.firstIndex(of: "-qmSettingsPicture"), i + 1 < CommandLine.arguments.count {
            // Looking only: the General page drawn into a PNG without showing a window (add -qmDark for night).
            let dark = CommandLine.arguments.contains("-qmDark")
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: SettingsView.height), styleMask: [.titled], backing: .buffered, defer: false)
            w.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            let host = NSHostingView(rootView: SettingsView(model: model, close: {}, page: .general).background(Color(nsColor: .windowBackgroundColor)))
            host.frame = NSRect(x: 0, y: 0, width: 620, height: SettingsView.height); w.contentView = host
            let out = CommandLine.arguments[i + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                if let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) {
                    host.cacheDisplay(in: host.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: out))
                }
                exit(0)
            }
            return
        }
        if let i = CommandLine.arguments.firstIndex(of: "-hoGuideMenu"), i + 1 < CommandLine.arguments.count {
            // Guide picture: the real menu with invented files, texts and devices, photographed while open (add -qmDark for night).
            GuideShots.menu(self, to: CommandLine.arguments[i + 1]); return
        }
        if let i = CommandLine.arguments.firstIndex(of: "-hoGuideSettings"), i + 1 < CommandLine.arguments.count {
            // Guide picture: the real Settings window on the General page, kept behind other windows and photographed.
            GuideShots.settings(model, to: CommandLine.arguments[i + 1]); return
        }
        if let i = CommandLine.arguments.firstIndex(of: "-qmMenuRows"), i + 1 < CommandLine.arguments.count { DragFileRow.picture(to: CommandLine.arguments[i + 1]); exit(0) }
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
                    if CommandLine.arguments.contains("-qmInfoBox") {
                        // Made for the invented Orders page (900 × 420): the line points at the first total.
                        var i = Mark(kind: .text(origin: CGPoint(x: 610, y: 40), "Biggest order this week", size: 22, bold: false, box: true), colour: orange, width: 4)
                        i.info = true; i.tip = CGPoint(x: 578, y: 136)
                        st.marks = [i]
                        st.select(.info)
                    }
                    if CommandLine.arguments.contains("-qmSelectFirst") { st.select(.select); st.selection = st.marks[1].id }
                }
            }
            // -qmDragRect: a box drawn by simulated mouse events (the real drag path), then the clipboard is written to /tmp.
            if CommandLine.arguments.contains("-qmDragRect") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                    guard let ed = self.quickMark.editor else { return }
                    ed.state.select(.rectangle)
                    let c = ed.canvas, w = ed.window
                    func ev(_ t: NSEvent.EventType, _ p: NSPoint) -> NSEvent { NSEvent.mouseEvent(with: t, location: c.convert(p, to: nil), modifierFlags: [], timestamp: 0, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
                    c.mouseDown(with: ev(.leftMouseDown, NSPoint(x: 60, y: 60)))
                    c.mouseDragged(with: ev(.leftMouseDragged, NSPoint(x: 150, y: 100)))
                    c.mouseDragged(with: ev(.leftMouseDragged, NSPoint(x: 260, y: 140)))
                    c.mouseUp(with: ev(.leftMouseUp, NSPoint(x: 260, y: 140)))
                    NSLog("QMTEST marks=%d change=%d", ed.state.marks.count, ed.state.changeCount)
                    // As AMS Text Mate does after a drag: remember the clipboard, press ⌘C (= Copy), put the old one back.
                    let pb = NSPasteboard.general, old = pb.data(forType: .png)
                    ed.done()
                    if let old { pb.clearContents(); pb.setData(old, forType: .png) }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        let d = NSPasteboard.general.data(forType: .png)
                        try? d?.write(to: URL(fileURLWithPath: "/tmp/qmtest-clip.png"))
                        NSLog("QMTEST clip=%d", d?.count ?? -1)
                    }
                }
            }
            // -qmTextTurn (0.42): the demo text turned 30°, the Text tool with Turn 15°, and an empty typing box opened by a click.
            if CommandLine.arguments.contains("-qmTextTurn") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    guard let ed = self.quickMark.editor else { return }
                    var t = Mark(kind: .text(origin: CGPoint(x: 250, y: 130), "Most sold", size: 16, bold: true, box: true), colour: MarkColour.blue.ns, width: 4)
                    t.angle = -.pi / 12   // −15°
                    ed.state.marks.append(t)
                    ed.state.select(.text)
                    ed.state.turnText(by: 1)
                    let c = ed.canvas, w = ed.window
                    func ev(_ t: NSEvent.EventType, _ p: NSPoint) -> NSEvent { NSEvent.mouseEvent(with: t, location: c.convert(p, to: nil), modifierFlags: [], timestamp: 0, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
                    c.mouseDown(with: ev(.leftMouseDown, NSPoint(x: 90, y: 60)))
                    c.mouseUp(with: ev(.leftMouseUp, NSPoint(x: 90, y: 60)))
                }
            }
            // -qmExtras (0.43): one of each new mark on the invented Orders page, and a turned typing box with words.
            if CommandLine.arguments.contains("-qmExtras") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    guard let ed = self.quickMark.editor else { return }
                    let st = ed.state
                    var marker = Mark(kind: .pen([CGPoint(x: 15, y: 60), CGPoint(x: 60, y: 61)]), colour: MarkColour.yellow.ns, width: 16); marker.marker = true
                    var blur = Mark(kind: .hide(CGRect(x: 255, y: 50, width: 60, height: 18)), colour: .clear, width: 0); blur.hideStyle = .blur
                    var solid = Mark(kind: .hide(CGRect(x: 255, y: 80, width: 60, height: 18)), colour: .clear, width: 0); solid.hideStyle = .solid
                    var spot = Mark(kind: .rect(CGRect(x: 10, y: 105, width: 320, height: 26), filled: false, rounded: true), colour: .black, width: 3); spot.focus = .spotlight
                    var lens = Mark(kind: .rect(CGRect(x: 245, y: 50, width: 80, height: 80), filled: false, rounded: true), colour: .black, width: 3); lens.focus = .magnifier
                    let tick = Mark(kind: .counter(centre: CGPoint(x: 340, y: 60), label: "\u{2713}", radius: 9), colour: MarkColour.green.ns)
                    let cross = Mark(kind: .counter(centre: CGPoint(x: 340, y: 89), label: "\u{2715}", radius: 9), colour: MarkColour.red.ns)
                    var outl = Mark(kind: .text(origin: CGPoint(x: 120, y: 150), "Outlined", size: 18, bold: true, box: false), colour: MarkColour.blue.ns); outl.outline = true; outl.angle = -.pi / 12
                    st.marks = CommandLine.arguments.contains("-qmNoSpot") ? [marker, blur, solid, tick, cross, outl] : [marker, blur, solid, spot, lens, tick, cross, outl]
                    st.select(.text)
                    st.textAngle = 30
                    st.armedWords = "Turned box"
                    let c = ed.canvas, w = ed.window
                    func ev(_ t: NSEvent.EventType, _ p: NSPoint) -> NSEvent { NSEvent.mouseEvent(with: t, location: c.convert(p, to: nil), modifierFlags: [], timestamp: 0, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
                    c.mouseDown(with: ev(.leftMouseDown, NSPoint(x: 140, y: 30)))
                    c.mouseUp(with: ev(.leftMouseUp, NSPoint(x: 140, y: 30)))
                }
            }
            // -qmLens (0.44): a blurred card number, a Magnifier dragged beside it (the real drag path), then Select on the lens.
            // + -qmEditTurn: a text is double-clicked for changing and turned two steps while its box is open.
            if CommandLine.arguments.contains("-qmLens") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    guard let ed = self.quickMark.editor else { return }
                    let st = ed.state, c = ed.canvas, w = ed.window
                    func ev(_ t: NSEvent.EventType, _ p: NSPoint, clicks: Int = 1) -> NSEvent { NSEvent.mouseEvent(with: t, location: c.convert(p, to: nil), modifierFlags: [], timestamp: 0, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: clicks, pressure: 1)! }
                    var blur = Mark(kind: .hide(CGRect(x: 280, y: 50, width: 118, height: 18)), colour: .clear, width: 0); blur.hideStyle = .blur
                    let words = Mark(kind: .text(origin: CGPoint(x: 20, y: 170), "Check this", size: 16, bold: true, box: false), colour: MarkColour.blue.ns)
                    st.marks = [blur, words]
                    st.focusKind = .magnifier; st.select(.focus)
                    c.mouseDown(with: ev(.leftMouseDown, NSPoint(x: 320, y: 60)))
                    c.mouseDragged(with: ev(.leftMouseDragged, NSPoint(x: 260, y: 100)))
                    c.mouseDragged(with: ev(.leftMouseDragged, NSPoint(x: 200, y: 128)))
                    c.mouseUp(with: ev(.leftMouseUp, NSPoint(x: 200, y: 128)))
                    st.select(.select)
                    if CommandLine.arguments.contains("-qmEditTurn") {
                        c.mouseDown(with: ev(.leftMouseDown, NSPoint(x: 40, y: 178), clicks: 2))
                        st.turnText(by: 2)
                    } else {
                        c.mouseDown(with: ev(.leftMouseDown, NSPoint(x: 200, y: 128)))
                        c.mouseUp(with: ev(.leftMouseUp, NSPoint(x: 200, y: 128)))
                    }
                }
            }
            // -qmDemoHide: one Hide mark (mosaic) over the account number of the invented invoice picture, for the guide picture.
            if CommandLine.arguments.contains("-qmDemoHide") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    guard let st = self.quickMark.editor?.state else { return }
                    st.marks = [Mark(kind: .hide(CGRect(x: 24, y: 167, width: 436, height: 40)), colour: MarkColour.red.ns, width: 4)]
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
        QuickMarkController.sendHookDone = { [weak self] url, done in
            guard let self else { done(false); return }
            self.sendToPhone([url], finished: done)
        }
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
        item = NSStatusBar.system.statusItem(withLength: 18)   // 0.48.2: as wide as the picture; the square was 22, with 2 empty points on each side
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
        let show = UNNotificationAction(identifier: "show", title: "Show in Finder", options: [.foreground])
        let copy = UNNotificationAction(identifier: "copy", title: "Copy", options: [])
        let mark = UNNotificationAction(identifier: "mark", title: "Mark", options: [.foreground])
        center.setNotificationCategories([
            UNNotificationCategory(identifier: "received", actions: [show], intentIdentifiers: []),
            UNNotificationCategory(identifier: "receivedFile", actions: [copy, show], intentIdentifiers: []),
            UNNotificationCategory(identifier: "receivedPicture", actions: [mark, copy, show], intentIdentifiers: []),
        ])
        try? FileManager.default.removeItem(at: Self.notifyTemp)   // pictures copied for earlier notifications
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        if UserDefaults.standard.object(forKey: "settings") == nil { model.save(model.settings); model.applyLogin() }

        ConnectionWatch.shared.start()
        Task { @MainActor in
            guard let r = await model.start(), let t = model.transport else { return }
            receiver = r
            watcher = InboxWatcher(inbox: t.inbox, iCloud: t.isICloud) { [weak self] in self?.scan() }
            scan()
            beatOnce()
            // Misses from short wake-ups in the night do not count once the Mac is really awake.
            NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
                guard let self else { return }
                self.queue.async { self.missedBeats = 0; self.beaten = false }
                ConnectionWatch.shared.setStuck(false)
            }
            beat = Timer.scheduledTimer(withTimeInterval: Heartbeat.interval, repeats: true) { [weak self] _ in self?.beatOnce() }
            // Old day folders to the Bin (only with the switch on): at the start, then once a day.
            model.tidyOldFolders()
            tidyTimer = Timer.scheduledTimer(withTimeInterval: 86400, repeats: true) { [weak self] _ in self?.model.tidyOldFolders() }
        }
    }

    /// The heartbeat: lets the phone show "Mac last seen 2 min ago".
    private var missedBeats = 0, beaten = false   // only touched on `queue`
    private func beatOnce() {
        guard let t = model.transport else { return }
        ConnectionWatch.shared.check()
        queue.async { [self] in
            // 0.50: did iCloud take the last sign of life? Three misses in a row = it is not taking this Mac's files.
            if t.isICloud {
                missedBeats = beaten && !CoordinatedFiles.isUploaded(t.heartbeatURL) ? missedBeats + 1 : 0
                let stuck = missedBeats >= ICloudPause.macMisses
                DispatchQueue.main.async { ConnectionWatch.shared.setStuck(stuck) }
            }
            t.writeHeartbeat(Date())
            beaten = true
        }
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
            case .history(let name): self.quickMark.openShot(named: name)
            case .openHistory: self.quickMark.showHistory()
            }
        }
    }

    private func sendToPhone(_ urls: [URL], cleanup: (() -> Void)? = nil, finished: ((Bool) -> Void)? = nil) {
        guard !urls.isEmpty else { cleanup?(); finished?(false); return }
        Task { @MainActor in
            if model.transport == nil { _ = await model.start() }
            let r = await model.sendToPhone(urls)
            cleanup?()
            if let p = r.problems.first { model.problem = p }
            finished?(r.problems.isEmpty && !r.sent.isEmpty)
            if !r.sent.isEmpty {
                let pause = ConnectionWatch.shared.pause
                post(title: pause == nil ? "Sent to your iPhone" : "Waiting to go to your iPhone",
                     body: r.sent.count == 1 ? r.sent[0] : "\(r.sent.count) files", subtitle: pause?.line, paths: [])
            }
        }
    }

    // MARK: Clipboard to the iPhone (0.21)

    private enum ClipboardContent { case files([URL]), picture(NSImage), text(String) }

    /// What the clipboard holds that can travel: copied files first, then a picture, then text.
    private func clipboardContent() -> ClipboardContent? {
        let pb = NSPasteboard.general
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty { return .files(urls) }
        if let img = (pb.readObjects(forClasses: [NSImage.self], options: nil) as? [NSImage])?.first { return .picture(img) }
        if let t = pb.string(forType: .string), !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return .text(t) }
        return nil
    }

    /// Only looks at the kinds of thing on the clipboard (cheap, reads no picture data) — used when the menu opens.
    private func clipboardHasContent() -> Bool {
        let pb = NSPasteboard.general
        if pb.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) { return true }
        if pb.canReadObject(forClasses: [NSImage.self], options: nil) { return true }
        return pb.types?.contains(.string) ?? false
    }

    @objc private func sendClipboard() {
        guard let content = clipboardContent() else { return }
        switch content {
        case .files(let urls):
            // Files copied in Finder may be out of reach of this app: try reading first and say so plainly.
            let refused = urls.contains { u in
                guard let h = try? FileHandle(forReadingFrom: u) else { return FileManager.default.fileExists(atPath: u.path) }
                try? h.close(); return false
            }
            if refused { model.problem = "Hand Over cannot read files copied in Finder. Drop them on the menu bar sign instead."; return }
            sendToPhone(urls)
        case .picture, .text:
            let dir = Self.notifyTemp.deletingLastPathComponent().appendingPathComponent("handover-clip-\(UUID().uuidString)", isDirectory: true)
            let now = Date()
            do {
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let file: URL
                if case .picture(let img) = content {
                    file = dir.appendingPathComponent(ClipboardName.picture(date: now))
                    guard let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                          let png = rep.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
                    try png.write(to: file)
                } else if case .text(let t) = content {
                    file = dir.appendingPathComponent(ClipboardName.text(date: now))
                    try Data(t.utf8).write(to: file)
                } else { return }
                sendToPhone([file], cleanup: { try? FileManager.default.removeItem(at: dir) })
            } catch {
                try? FileManager.default.removeItem(at: dir)
                model.problem = "The clipboard could not be prepared for sending."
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
                    if !result.received.isEmpty {
                        self.model.addRecent(result.received)
                        self.clipboardPictureIfWanted(result.received)
                        self.notify(result.received); self.playArrival(ArrivalKind.of(result.received)); self.setBarImage(arrived: true)
                    }
                    self.model.problem = result.errors.first
                    if self.again { self.again = false; self.scan() }
                }
            }
        }
    }

    /// The chosen sound on arrival (a setting, on by default).
    private func playArrival(_ kinds: [ArrivalKind]) {
        let set = model.settings
        guard set.soundOnArrival else { return }
        ArrivalPlayer.arrived(set, kinds)
    }

    /// 0.21: an arriving picture goes onto the clipboard (several together: the newest wins).
    private func clipboardPictureIfWanted(_ items: [Received]) {
        guard model.settings.pictureToClipboard, let u = Self.newestPicture(items) else { return }
        Self.copyToClipboard(u)
    }

    /// The newest picture among arrivals: by the file's date, the later one in the list when dates are equal.
    private static func newestPicture(_ items: [Received]) -> URL? {
        let pics = items.compactMap { $0.url }.filter { PictureItem.isPicture(name: $0.lastPathComponent) }
        func date(_ u: URL) -> Date { (try? u.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast }
        var best: URL?
        for u in pics where best == nil || date(u) >= date(best!) { best = u }
        return best
    }

    /// A picture: the image and the file on the clipboard (one item, so it pastes into Mail, Notes, Slack and Finder).
    /// Any other file: the file.
    static func copyToClipboard(_ url: URL) {
        let pb = NSPasteboard.general
        pb.clearContents()
        guard PictureItem.isPicture(name: url.lastPathComponent) else { pb.writeObjects([url as NSURL]); return }
        let item = NSPasteboardItem()
        if let img = NSImage(contentsOf: url), let tiff = img.tiffRepresentation {
            item.setData(tiff, forType: .tiff)
            if let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) { item.setData(png, forType: .png) }
        }
        item.setString(url.absoluteString, forType: .fileURL)
        pb.writeObjects([item])
    }

    private static var notifyTemp: URL { FileManager.default.temporaryDirectory.appendingPathComponent("handover-notify", isDirectory: true) }

    /// Copies made for earlier notifications that are over a day old go away each time a new one is made.
    private static func clearOldNotifyCopies() {
        let fm = FileManager.default
        let cutoff = Date().addingTimeInterval(-86400)
        for u in (try? fm.contentsOfDirectory(at: notifyTemp, includingPropertiesForKeys: [.creationDateKey])) ?? [] {
            let d = (try? u.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()
            if d < cutoff { try? fm.removeItem(at: u) }
        }
    }

    private func notify(_ items: [Received]) {
        let files = items.filter { $0.url != nil }
        let texts = items.filter { $0.url == nil }
        var parts: [String] = []
        if !files.isEmpty { parts.append(files.count == 1 ? "Received 1 file" : "Received \(files.count) files") }
        if !texts.isEmpty { parts.append(texts.count == 1 ? "Copied to the clipboard" : "Copied the last of \(texts.count) texts to the clipboard") }
        let sub = items.count == 1 ? (files.first?.url?.lastPathComponent ?? String((texts.first?.text ?? "").prefix(80))) : nil
        post(title: "AMS Hand Over", body: parts.joined(separator: " · "), subtitle: sub, paths: files.compactMap { $0.url?.path },
             primary: Self.newestPicture(items) ?? files.last?.url)
    }

    /// `primary`: the one file that "Mark" and "Copy" act on; a picture also shows small in the notification.
    private func post(title: String, body: String, subtitle: String? = nil, paths: [String], primary: URL? = nil) {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        if let subtitle { c.subtitle = subtitle }
        if !paths.isEmpty {
            c.categoryIdentifier = "received"; c.userInfo = ["paths": paths]
            if let primary {
                c.userInfo = ["paths": paths, "primary": primary.path]
                if PictureItem.isPicture(name: primary.lastPathComponent) {
                    c.categoryIdentifier = "receivedPicture"
                    // The system moves an attachment's file away, so it gets a copy in a temp folder.
                    Self.clearOldNotifyCopies()
                    let dir = Self.notifyTemp.appendingPathComponent(UUID().uuidString, isDirectory: true)
                    let copy = dir.appendingPathComponent(primary.lastPathComponent)
                    if (try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)) != nil,
                       (try? FileManager.default.copyItem(at: primary, to: copy)) != nil,
                       let a = try? UNNotificationAttachment(identifier: "picture", url: copy) { c.attachments = [a] }
                } else { c.categoryIdentifier = "receivedFile" }
            }
        }
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        let paths = info["paths"] as? [String] ?? []
        let primary = (info["primary"] as? String).map { URL(fileURLWithPath: $0) }
        switch response.actionIdentifier {
        case "mark": if let primary { quickMark.openPicture(primary) }
        case "copy": if let primary { Self.copyToClipboard(primary) }
        default: NSWorkspace.shared.activateFileViewerSelecting(paths.map { URL(fileURLWithPath: $0) })
        }
        done()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent n: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        done([.banner])
    }

    // MARK: Menu

    /// The menu bar sign: pen in a tray. From an arrival until the menu is opened the tray is green;
    /// the pen keeps its normal colour (0.13; 0.11 turned the whole sign green, 0.10 had a dot).
    private func setBarImage(arrived: Bool) {
        guard item != nil, let base = NSImage(named: "TrayPen") else { return }   // no status item in guide-picture mode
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
        if let pause = ConnectionWatch.shared.pause {
            // 0.49: why nothing leaves; without internet a click opens the Mac's network settings.
            let off = pause == .offline
            let m = NSMenuItem(title: off ? "No internet: files wait – open settings" : "iCloud is not taking this Mac\u{2019}s files just now",
                               action: off ? #selector(openNetworkSettings) : nil, keyEquivalent: "")
            m.target = self; m.isEnabled = off
            m.image = NSImage(systemSymbolName: "wifi.exclamationmark", accessibilityDescription: nil)?
                .withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: [.systemOrange]))
            m.toolTip = off ? "Files go on their own when the internet is back." : "Nothing is lost; files go on their own when iCloud takes them again."
            menu.addItem(m)
            menu.addItem(.separator())
        }
        quickMark.largeMenuPictures = model.settings.largeMenuPictures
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
                // 0.28: the row itself can be dragged into a folder or another app; a click still shows it in Finder.
                let m = NSMenuItem(title: r.name, action: nil, keyEquivalent: "")
                m.view = DragFileRow(url: URL(fileURLWithPath: r.path), width: max(menu.size.width, 320), large: model.settings.largeMenuPictures)
                m.toolTip = "Drag into a folder or an app. Click to show in Finder. Copy puts the file on the clipboard."
                menu.addItem(m)
            }
        }
        menu.addItem(.separator())
        // One grey line per device that has ever been seen: green tick when fresh, a clock otherwise (a sleeping phone is no problem).
        if let t = model.transport {
            let now = Date()
            for kind in ["iPhone", "iPad"] {
                guard let seen = t.lastSeen(kind: kind) else { continue }
                let m = NSMenuItem(title: Heartbeat.text(lastSeen: seen, now: now, name: kind), action: nil, keyEquivalent: "")
                m.isEnabled = false
                if Heartbeat.isFresh(lastSeen: seen, now: now) {
                    let cfg = NSImage.SymbolConfiguration(paletteColors: [.systemGreen])
                    m.image = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: "Seen a moment ago")?.withSymbolConfiguration(cfg)
                } else {
                    m.image = NSImage(systemSymbolName: "clock", accessibilityDescription: "Seen a while ago")
                }
                menu.addItem(m)
            }
        }
        let toPhone = NSMenuItem(title: "Send to iPhone…", action: #selector(chooseForPhone), keyEquivalent: "")
        toPhone.target = self
        toPhone.image = NSImage(systemSymbolName: "iphone.and.arrow.forward", accessibilityDescription: nil)
        menu.addItem(toPhone)
        let clip = NSMenuItem(title: "Send clipboard to iPhone", action: #selector(sendClipboard), keyEquivalent: "")
        clip.target = self
        clip.image = NSImage(systemSymbolName: "arrow.up.doc.on.clipboard", accessibilityDescription: nil)
        if !clipboardHasContent() { clip.title = "Send clipboard to iPhone (clipboard is empty)"; clip.action = nil; clip.isEnabled = false }
        menu.addItem(clip)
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

    @objc private func openNetworkSettings() {
        if let u = URL(string: "x-apple.systempreferences:com.apple.Network-Settings.extension") { NSWorkspace.shared.open(u) }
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


/// One received file in the menu: picture + name, drag it out (copies the file), click = show in Finder, "Copy" button = file on the clipboard.
final class DragFileRow: NSView, NSDraggingSource {
    let url: URL
    private var hover = false
    private var downAt: NSPoint?
    private let icon = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private let copyButton = NSButton(title: "Copy", target: nil, action: nil)

    init(url: URL, width: CGFloat, large: Bool = true) {
        self.url = url
        let side = CGFloat(MenuThumb.side(large: large)), rowH = CGFloat(MenuThumb.row(large: large))
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: rowH))
        autoresizingMask = [.width]   // 0.38: the row follows the menu's final width, so every Copy button sits at the right edge
        let img = NSImage(contentsOf: url) ?? NSWorkspace.shared.icon(forFile: url.path)
        icon.image = img; icon.imageScaling = .scaleProportionallyUpOrDown
        icon.frame = NSRect(x: 14, y: (rowH - side) / 2, width: side, height: side)
        label.stringValue = url.lastPathComponent
        label.font = .menuFont(ofSize: 0); label.lineBreakMode = .byTruncatingMiddle
        let textX = 14 + side + 8
        label.frame = NSRect(x: textX, y: (rowH - 18) / 2, width: width - textX - 78, height: 18)
        label.autoresizingMask = [.width]
        copyButton.bezelStyle = .inline; copyButton.controlSize = .small
        copyButton.image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: nil); copyButton.imagePosition = .imageLeading
        copyButton.target = self; copyButton.action = #selector(copyFile)
        copyButton.sizeToFit()
        copyButton.frame.origin = NSPoint(x: width - copyButton.frame.width - 12, y: (rowH - copyButton.frame.height) / 2)
        copyButton.autoresizingMask = [.minXMargin]
        copyButton.toolTip = "Put the file on the clipboard, then paste it into a folder or an app with \u{2318}V"
        copyButton.setAccessibilityIdentifier("receivedCopy")
        [icon, label, copyButton].forEach(addSubview)
        setAccessibilityIdentifier("receivedRow")
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        guard hover else { return }
        NSColor.selectedContentBackgroundColor.withAlphaComponent(0.25).setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 1), xRadius: 5, yRadius: 5).fill()
    }
    override func mouseEntered(with e: NSEvent) { hover = true; needsDisplay = true }
    override func mouseExited(with e: NSEvent) { hover = false; needsDisplay = true }
    override func mouseDown(with e: NSEvent) { downAt = e.locationInWindow }
    override func mouseDragged(with e: NSEvent) {
        guard let start = downAt, hypot(e.locationInWindow.x - start.x, e.locationInWindow.y - start.y) > 3 else { return }
        downAt = nil
        let item = NSDraggingItem(pasteboardWriter: url as NSURL)
        item.setDraggingFrame(icon.frame, contents: icon.image)
        beginDraggingSession(with: [item], event: e, source: self)
    }
    override func mouseUp(with e: NSEvent) {
        guard downAt != nil else { return }
        downAt = nil
        enclosingMenuItem?.menu?.cancelTracking()
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
    func draggingSession(_ s: NSDraggingSession, sourceOperationMaskFor c: NSDraggingContext) -> NSDragOperation { .copy }
    func draggingSession(_ s: NSDraggingSession, endedAt p: NSPoint, operation: NSDragOperation) {
        enclosingMenuItem?.menu?.cancelTracking()
    }
    @objc private func copyFile() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([url as NSURL])
        copyButton.title = "Copied"
        copyButton.contentTintColor = .systemGreen
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.enclosingMenuItem?.menu?.cancelTracking() }
    }
}

#if DEBUG
/// Guide pictures (DEBUG only, on a test copy): real windows photographed by the Mac's own screencapture, invented content only.
enum GuideShots {
    static var dark: Bool { CommandLine.arguments.contains("-qmDark") }

    static func capture(window id: Int, to path: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        p.arguments = ["-x", "-o", "-l", String(id), path]
        try? p.run(); p.waitUntilExit()
    }

    /// The windows of this app at or above `level`, frontmost first.
    static func ownWindows(minLevel: Int) -> [Int] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.filter { ($0[kCGWindowOwnerPID as String] as? Int32) == getpid() && (($0[kCGWindowLayer as String] as? Int) ?? 0) >= minLevel }
            .compactMap { $0[kCGWindowNumber as String] as? Int }
    }

    static func menu(_ app: AppDelegate, to path: String) {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("hoGuide"); try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        let pics: [(String, NSColor)] = [("Screenshot 2026-12-15 10.27.41.png", .systemBlue), ("Screenshot 2026-12-15 09.41.45.png", .systemOrange), ("Invented notes.txt", .clear)]
        var recent: [RecentItem] = []
        let now = Date()
        for (n, (name, colour)) in pics.enumerated() {
            let u = tmp.appendingPathComponent(name)
            if colour == .clear { try? "Invented".write(to: u, atomically: true, encoding: .utf8) } else {
                let size = n == 0 ? NSSize(width: 300, height: 650) : NSSize(width: 640, height: 400)
                let img = NSImage(size: size, flipped: false) { r in
                    NSColor.white.setFill(); r.fill(); colour.setFill(); r.insetBy(dx: 30, dy: 60).fill()
                    NSColor.systemGreen.setFill(); NSRect(x: 30, y: size.height - 50, width: size.width - 60, height: 30).fill(); return true }
                if let t = img.tiffRepresentation, let png = NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:]) { try? png.write(to: u) }
            }
            recent.append(RecentItem(name: name, path: u.path, date: now))
        }
        recent.insert(RecentItem(name: "https://example.com/invented-page", path: "", date: now, text: "https://example.com/invented-page"), at: 1)
        recent.append(RecentItem(name: "Buy oat milk and coffee beans", path: "", date: now, text: "Buy oat milk and coffee beans"))
        MacModel.shared.recent = recent
        let menu = NSMenu()
        menu.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        app.menuNeedsUpdate(menu)
        // Invented device lines, as the heartbeat would give them, just above Send to iPhone.
        if let at = menu.items.firstIndex(where: { $0.title.hasPrefix("Send to iPhone") }) {
            let phone = NSMenuItem(title: Heartbeat.text(lastSeen: now.addingTimeInterval(-20), now: now, name: "iPhone"), action: nil, keyEquivalent: "")
            phone.isEnabled = false
            phone.image = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil)?.withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: [.systemGreen]))
            let pad = NSMenuItem(title: Heartbeat.text(lastSeen: now.addingTimeInterval(-3 * 3600), now: now, name: "iPad"), action: nil, keyEquivalent: "")
            pad.isEnabled = false
            pad.image = NSImage(systemSymbolName: "clock", accessibilityDescription: nil)
            menu.insertItem(pad, at: at); menu.insertItem(phone, at: at)
        }
        let t = Timer(timeInterval: 1.2, repeats: false) { _ in
            if let id = ownWindows(minLevel: 20).first { capture(window: id, to: path) }
            menu.cancelTracking()
            exit(0)
        }
        RunLoop.main.add(t, forMode: .common)
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1400, height: 900)
        menu.popUp(positioning: nil, at: NSPoint(x: screen.maxX - 420, y: screen.maxY - 4), in: nil)
        exit(0)
    }

    static func settings(_ model: MacModel, to path: String) {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: SettingsView.height), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "AMS Hand Over Mac"
        model.settings.destinationPath = "/Users/you/Downloads/Hand Over"; model.settings.destinationBookmark = nil   // invented, never saved
        w.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        w.contentView = NSHostingView(rootView: SettingsView(model: model, close: {}, page: .general))
        w.center()
        w.orderFrontRegardless()   // on screen for a second and a half: a window fully behind others gives no picture
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            capture(window: w.windowNumber, to: path)
            exit(0)
        }
    }
}

extension DragFileRow {
    /// Launch argument -qmMenuRows <png>: three Last received rows with invented pictures, built narrow and then widened
    /// like the real menu does, drawn day and night side by side into one PNG. For looking only.
    static func picture(to path: String) {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("qmMenuRows"); try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        let samples: [(String, NSColor, NSSize)] = [("Screenshot 2026-12-15 10.27.41.png", .systemBlue, NSSize(width: 300, height: 650)),
                                                    ("Screenshot 2026-12-15 09.41.45.png", .systemOrange, NSSize(width: 640, height: 400)),
                                                    ("Invented notes.txt", .clear, .zero)]
        var urls: [URL] = []
        for (name, colour, size) in samples {
            let u = tmp.appendingPathComponent(name)
            if size == .zero { try? "Invented".write(to: u, atomically: true, encoding: .utf8) } else {
                let img = NSImage(size: size, flipped: false) { r in
                    NSColor.white.setFill(); r.fill(); colour.setFill(); r.insetBy(dx: 30, dy: 60).fill()
                    NSColor.systemGreen.setFill(); NSRect(x: 30, y: size.height - 50, width: size.width - 60, height: 30).fill(); return true }
                if let t = img.tiffRepresentation, let png = NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:]) { try? png.write(to: u) }
            }
            urls.append(u)
        }
        let width: CGFloat = 440
        let large = !CommandLine.arguments.contains("-qmMenuSmall")
        let rowsHeight = CGFloat(MenuThumb.row(large: large)) * CGFloat(urls.count)
        let out = NSImage(size: NSSize(width: width * 2, height: rowsHeight))
        out.lockFocus()
        for (col, name) in [NSAppearance.Name.aqua, .darkAqua].enumerated() {
            let box = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: rowsHeight))
            box.appearance = NSAppearance(named: name); box.autoresizesSubviews = false
            for (n, u) in urls.enumerated() {
                let row = DragFileRow(url: u, width: 320 + CGFloat(n) * 20, large: large)   // stepped widths, as the growing menu gave them
                row.frame.origin.y = CGFloat(MenuThumb.row(large: large)) * CGFloat(urls.count - 1 - n)
                box.addSubview(row)
            }
            for v in box.subviews { v.setFrameSize(NSSize(width: width, height: v.frame.height)) }
            box.setFrameSize(NSSize(width: width, height: box.frame.height))
            for case let r as DragFileRow in box.subviews { print("qmMenuRows row \(r.frame.width) copy right edge \(r.copyButton.frame.maxX) label \(r.label.frame)") }
            box.appearance?.performAsCurrentDrawingAppearance {
                NSColor.windowBackgroundColor.setFill(); NSRect(x: CGFloat(col) * width, y: 0, width: width, height: box.frame.height).fill()
            }
            if let rep = box.bitmapImageRepForCachingDisplay(in: box.bounds) {
                box.cacheDisplay(in: box.bounds, to: rep)
                rep.draw(in: NSRect(x: CGFloat(col) * width, y: 0, width: width, height: box.frame.height), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
            }
        }
        out.unlockFocus()
        if let t = out.tiffRepresentation, let png = NSBitmapImageRep(data: t)?.representation(using: .png, properties: [:]) { try? png.write(to: URL(fileURLWithPath: path)) }
    }
}
#endif

/// Plays the arrival sound or says the arrival words, for a real arrival and for a try-out in Settings. It follows the Mac's own volume.
/// Main thread only.
enum ArrivalPlayer {
    private static var lastRing: Date?
    private static var playing: NSSound?
    private static var turn = 0
    private static var voice = AVSpeechSynthesizer()
    private static var trying = false
    /// The kinds given to the voice since it last stopped, and when each was last announced.
    private static var saying: Set<ArrivalKind> = []
    private static var said: [ArrivalKind: Date] = [:]

    /// Each kind that arrived is said once, one after the other, also when it lands while another is being said.
    static func arrived(_ set: MacSettings, _ kinds: [ArrivalKind]) {
        let now = Date(), short = ArrivalRing.length(twice: set.arrivalTwice)
        guard set.arrivalSpeaks, !AVSpeechSynthesisVoice.speechVoices().isEmpty else {
            guard trying || ArrivalRing.mayStart(last: lastRing, now: now, length: short) else { return }
            lastRing = now
            trying = false
            play(set.arrivalSound, twice: set.arrivalTwice)
            return
        }
        // A try-out in Settings is no announcement: the arrival takes over. Words that hang longer than `longest` are ended too.
        // Just after the start the voice does not yet report that it speaks, so a recent start counts as speaking.
        let last = said.values.max()
        let busy = voice.isSpeaking || !ArrivalRing.mayStart(last: last, now: now, length: 1.5)
        let goesOn = !trying && busy && !ArrivalRing.mayStart(last: last, now: now, length: ArrivalWords.longest)
        #if DEBUG
        NSLog("arrival %@ speaking %d goesOn %d", kinds.map(\.rawValue).joined(separator: "+"), voice.isSpeaking ? 1 : 0, goesOn ? 1 : 0)
        #endif
        // The same kind is not said again while it is being said, nor right after.
        let new = trying ? kinds : kinds.filter { k in
            !(goesOn && saying.contains(k)) && ArrivalRing.mayStart(last: said[k], now: now, length: short)
        }
        guard !new.isEmpty else { return }
        if !goesOn { stop() }
        trying = false
        for k in new { said[k] = now; say(set, k) }
    }

    /// A click in Settings.
    static func tryOut(_ set: MacSettings, _ kind: ArrivalKind = .picture) { trying = true; play(set, kind) }

    /// Settings closes: a try-out ends with it, a real arrival is heard to its end.
    static func endTryOut() { if trying { stop(); trying = false } }

    private static func play(_ set: MacSettings, _ kind: ArrivalKind) {
        if set.arrivalSpeaks, !AVSpeechSynthesisVoice.speechVoices().isEmpty { stop(); say(set, kind) } else { play(set.arrivalSound, twice: set.arrivalTwice) }
    }

    private static func stop() {
        turn += 1
        playing?.stop()
        voice.stopSpeaking(at: .immediate)
        saying = []
        voice = AVSpeechSynthesizer()   // a fresh one: words given right after a stop can get lost
    }

    /// 0.58: the voices to choose from, without Apple's joke voices.
    static func voices(_ language: String) -> [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix(language) && !$0.voiceTraits.contains(.isNoveltyVoice) }
            .sorted { ($0.name, $0.language) < ($1.name, $1.language) }
    }

    /// 0.57: says the words: in the chosen voice, else (or when that one is gone) in one of their language.
    /// After the words already waiting; the caller stops first if they should end.
    private static func say(_ set: MacSettings, _ kind: ArrivalKind) {
        let waits = !saying.isEmpty
        saying.insert(kind)
        let words = ArrivalWords.said(set.words(kind), kind)
        for i in 0..<(set.arrivalTwice ? 2 : 1) {
            let u = AVSpeechUtterance(string: words)
            if let v = set.arrivalVoice.flatMap({ AVSpeechSynthesisVoice(identifier: $0) }) {
                u.voice = v
            } else if let l = ArrivalWords.language(words), !AVSpeechSynthesisVoice.currentLanguageCode().hasPrefix(l) {
                u.voice = AVSpeechSynthesisVoice(language: ["en": "en-GB", "de": "de-DE", "sv": "sv-SE"][l] ?? l)
            }
            u.rate = set.arrivalPace.rate
            u.volume = ArrivalRing.volume
            if i > 0 || waits { u.preUtteranceDelay = ArrivalWords.pause }
            voice.speak(u)
        }
    }

    /// A new sound ends the one before it, also its second strike.
    private static func play(_ sound: ArrivalSound, twice: Bool) {
        stop()
        let mine = turn
        strike(sound)
        guard twice else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + ArrivalRing.gap) { if mine == turn { strike(sound) } }
    }

    private static func strike(_ sound: ArrivalSound) {
        playing?.stop()
        guard let s = NSSound(named: sound.rawValue)?.copy() as? NSSound else { NSSound.beep(); return }   // a copy: the shared one may play elsewhere in the app
        s.volume = ArrivalRing.volume
        playing = s
        s.play()
    }
}

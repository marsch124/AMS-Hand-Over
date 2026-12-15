import SwiftUI
import AppKit
import QuickMarkCore

final class QuickMarkController: NSObject {
    private var hotKeys: HotKeyCenter?
    let capture = CaptureController()
    /// 0.39: Settings choice "Pictures in the menu"; the app sets it before each menu is built.
    var largeMenuPictures = true
    private let textCapture = TextCaptureController()
    var editor: EditorController?
    /// Set by the app: hands a finished picture to the iPhone through Hand Over.
    static var sendHook: (URL) -> Void = { _ in }
    /// Like `sendHook`, but tells when the send really ended (true = sent, false = could not send).
    static var sendHookDone: (URL, @escaping (Bool) -> Void) -> Void = { _, done in done(false) }
    /// Set by the app: opens Settings (\u{2318},), in front of a picture being marked.
    static var settingsHook: () -> Void = {}
    @objc private func openSettings() { Self.settingsHook() }
    /// The amber line at the top of the menu: Settings on the Keys page.
    @objc private func openKeysPage() { SettingsWindowController.show(model: MacModel.shared, page: .keys) }

    func start() {
        AppSettings.register()
        installMainMenu()
        hotKeys = HotKeyCenter { [weak self] in self?.run($0) }
        capture.onCaptured = { [weak self] image, rect in
            self?.edit(image, rect)
            self?.editor?.copyAtOnce()   // 0.24: on the clipboard at once
        }
        capture.onTextCaptured = { [weak self] image, rect in self?.textCapture.show(image: image, near: rect, language: AppSettings.language) }
    }

    private func addAction(_ menu: NSMenu, _ a: CaptureAction, symbol: String) {
        let item = NSMenuItem(title: a.title, action: #selector(menuAction(_:)), keyEquivalent: "")
        item.representedObject = a.rawValue
        item.target = self
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        let c = AppSettings.combo(a)
        let name = KeyWords.keyName(c.keyCode).lowercased()
        if name.count == 1, let ch = name.first, ch.isLetter || ch.isNumber {   // 0.19: letters incl. Å Ä Ö; never ´ ¨ + < as menu keys
            item.keyEquivalent = name
            var m: NSEvent.ModifierFlags = []
            if c.modifiers & KeyCombo.control != 0 { m.insert(.control) }
            if c.modifiers & KeyCombo.option != 0 { m.insert(.option) }
            if c.modifiers & KeyCombo.command != 0 { m.insert(.command) }
            if c.modifiers & KeyCombo.shift != 0 { m.insert(.shift) }
            item.keyEquivalentModifierMask = m
        }
        menu.addItem(item)
    }

    /// The Quick Mark part of the menu bar menu (the app adds its own items around it).
    func addMenuItems(to menu: NSMenu) {
        if !HotKeyStatus.taken.isEmpty {
            let warn = NSMenuItem(title: CaptureRules.takenKeyMenuLine, action: #selector(openKeysPage), keyEquivalent: "")
            warn.target = self
            let img = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: nil)?
                .withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: [.systemOrange]))
            warn.image = img
            warn.identifier = NSUserInterfaceItemIdentifier("menu-keys-taken")
            menu.addItem(warn)
            menu.addItem(.separator())
        }
        addAction(menu, .area, symbol: "camera.viewfinder")
        addAction(menu, .window, symbol: "macwindow")
        addAction(menu, .fullScreen, symbol: "rectangle.dashed")
        addAction(menu, .text, symbol: "text.viewfinder")
        addAction(menu, .repeatArea, symbol: "arrow.counterclockwise")
        addAction(menu, .history, symbol: "clock.arrow.circlepath")
        let timer = NSMenuItem(title: "Timer capture", action: nil, keyEquivalent: "")
        timer.image = NSImage(systemSymbolName: "timer", accessibilityDescription: nil)
        let tsub = NSMenu()
        for (title, tag) in [false, true].flatMap({ full in TimerCapture.seconds.map { (TimerCapture.title(fullScreen: full, seconds: $0), TimerCapture.tag(fullScreen: full, seconds: $0)) } }) {
            let mi = NSMenuItem(title: title, action: #selector(timerAction(_:)), keyEquivalent: "")
            mi.tag = tag; mi.target = self
            tsub.addItem(mi)
        }
        timer.submenu = tsub
        menu.addItem(timer)
        let scroll = NSMenuItem(title: "Scrolling capture\u{2026}", action: #selector(scrollAction), keyEquivalent: "")
        scroll.target = self
        scroll.image = NSImage(systemSymbolName: "arrow.down.doc", accessibilityDescription: nil)
        menu.addItem(scroll)
        let rec = NSMenuItem(title: capture.isRecording ? "Stop recording" : "Record an area\u{2026}", action: #selector(recordAction), keyEquivalent: "")
        rec.target = self
        rec.image = NSImage(systemSymbolName: capture.isRecording ? "stop.circle" : "record.circle", accessibilityDescription: nil)
        menu.addItem(rec)
        menu.addItem(.separator())
        let open = NSMenuItem(title: "Open picture…", action: #selector(openPictureFromMenu), keyEquivalent: "o")
        open.target = self
        open.image = NSImage(systemSymbolName: "photo", accessibilityDescription: nil)
        menu.addItem(open)
        let recents = History.list()
        let recentItem = NSMenuItem(title: "Recent pictures", action: nil, keyEquivalent: "")
        recentItem.image = NSImage(systemSymbolName: "clock", accessibilityDescription: nil)
        let sub = NSMenu()
        if recents.isEmpty {
            let none = NSMenuItem(title: "No pictures yet", action: nil, keyEquivalent: "")
            none.isEnabled = false
            sub.addItem(none)
        } else {
            let hint = NSMenuItem(title: "Opens with the marks still editable", action: nil, keyEquivalent: "")
            hint.isEnabled = false
            sub.addItem(hint)
        }
        let df = DateFormatter(); df.dateFormat = "d MMM HH:mm"
        for r in recents {
            let mi = NSMenuItem(title: df.string(from: r.date), action: #selector(openRecent(_:)), keyEquivalent: "")
            mi.representedObject = r.folder
            mi.target = self
            if let img = NSImage(contentsOf: r.thumb) {
                let k = CGFloat(MenuThumb.recentSide(large: largeMenuPictures)) / max(img.size.width, img.size.height)
                img.size = NSSize(width: img.size.width * k, height: img.size.height * k)
                mi.image = img
            }
            sub.addItem(mi)
        }
        recentItem.submenu = sub
        menu.addItem(recentItem)
    }

    /// An accessory app shows no menu bar, but the Edit keys (⌘C, ⌘V, ⌘Z …) need these items to work.
    private func installMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu()
        let settings = NSMenuItem(title: "Settings\u{2026}", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        appMenu.addItem(settings)
        appMenu.addItem(NSMenuItem(title: "Quit AMS Hand Over Mac", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appItem.submenu = appMenu
        let editItem = NSMenuItem()
        main.addItem(editItem)
        let edit = NSMenu(title: "Edit")
        edit.addItem(NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"))
        let redo = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(redo)
        edit.addItem(.separator())
        edit.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        edit.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        edit.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        edit.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editItem.submenu = edit
        NSApp.mainMenu = main
    }

    @objc private func menuAction(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let a = CaptureAction(rawValue: raw) else { return }
        // Let the menu close first so it is not in the picture.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self.run(a) }
    }
    @objc private func timerAction(_ sender: NSMenuItem) {
        guard readyForNewPicture() else { return }
        let secs = sender.tag % 100
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            if sender.tag >= 200 { self.capture.beginTimedFullScreen(seconds: secs) } else { self.capture.beginTimed(seconds: secs, mode: .area) }
        }
    }
    @objc private func scrollAction() {
        guard readyForNewPicture() else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self.capture.beginScrolling() }
    }
    @objc private func recordAction() {
        if capture.isRecording { capture.stopRecording(); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self.capture.beginRecording() }
    }

    @objc private func openRecent(_ sender: NSMenuItem) {
        guard let folder = sender.representedObject as? URL else { return }
        openHistory(History.Item(folder: folder, date: Date()))
    }

    /// Reopens a picture from History at its own size, with its marks and crop, ready to change.
    func openHistory(_ item: History.Item) {
        guard readyForNewPicture(), let h = History.load(item) else { return }
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let vis = screen.visibleFrame
        let x = max(vis.minX, vis.midX - h.size.width / 2)
        let y = max(vis.minY + 60, vis.midY - h.size.height / 2 + 30)
        edit(h.image, NSRect(x: x, y: y, width: h.size.width, height: h.size.height))
        guard let e = editor else { return }
        if let id = UUID(uuidString: item.folder.lastPathComponent) { e.session = id }
        e.state.marks = h.marks
        e.state.crop = h.crop
        e.state.select(.select)
    }

    /// 0.25: the History window (the key ⌃⌥H, the menu line, amshandover://history).
    func showHistory() {
        HistoryWindowController.show { [weak self] name in self?.openShot(named: name) }
    }

    /// 0.24: a picture from Pictures › Hand Over history (a link from AMS Launch Mate): with its marks when
    /// History still has it, else as a plain picture.
    func openShot(named name: String) {
        if let item = ShotFolder.session(of: name) { openHistory(item); return }
        let url = ShotFolder.folder.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: url.path) { openPicture(url); return }
        NSApp.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = "That picture is no longer in Pictures › Hand Over history"
        a.informativeText = "Only the newest \(ShotHistory.keep) captures are kept there."
        a.runModal()
    }

    @objc private func openPictureFromMenu() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            NSApp.activate(ignoringOtherApps: true)
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [.image]
            panel.allowsMultipleSelection = false
            panel.title = "Open a picture to mark"
            if panel.runModal() == .OK, let url = panel.url { self.openPicture(url) }
        }
    }

    // MARK: Capture and edit

    func run(_ a: CaptureAction) {
        if a == .history { showHistory(); return }   // 0.25: no new picture is started, so a picture being marked stays
        if !readyForNewPicture() { return }
        switch a {
        case .area: capture.begin(.area)
        case .window: capture.begin(.window)
        case .fullScreen: capture.captureFullScreen()
        case .text: capture.begin(.text)
        case .repeatArea: capture.repeatLast()
        case .history: break
        }
    }

    /// A finished (or untouched) editor makes room for the next picture; one with marks not yet copied is brought to the front instead.
    private func readyForNewPicture() -> Bool {
        guard let e = editor else { return true }
        if e.state.finished || e.state.marks.isEmpty { e.cancel(copy: false); return true }
        e.window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        return false
    }

    func edit(_ image: CGImage, _ rect: NSRect) {
        let e = EditorController(image: image, screenRect: rect)
        e.onClose = { [weak self, weak e] in if self?.editor === e { self?.editor = nil } }
        editor = e
        e.show()
    }

    /// Opens a picture from the disk: shown at its natural size (Retina pictures at half the pixels), or smaller to fit the screen.
    func openPicture(_ url: URL) {
        guard readyForNewPicture() else { return }
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            NSApp.activate(ignoringOtherApps: true)
            let a = NSAlert()
            a.messageText = "That file is not a picture Hand Over can open"
            a.runModal()
            return
        }
        let screen = NSScreen.main ?? NSScreen.screens[0]
        let k = screen.backingScaleFactor
        var w = CGFloat(image.width) / k, h = CGFloat(image.height) / k
        let vis = screen.visibleFrame
        let fit = min(1, (vis.width * 0.9) / w, (vis.height * 0.8) / h)
        w *= fit; h *= fit
        let rect = NSRect(x: vis.midX - w / 2, y: vis.midY - h / 2 + 30, width: w, height: h)
        edit(image, rect)
    }
}

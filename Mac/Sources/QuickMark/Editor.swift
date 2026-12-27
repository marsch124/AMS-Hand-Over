import SwiftUI
import AppKit
import QuickMarkCore
import HandOverCore

/// Borderless windows must say they may take the keys, and may sit anywhere (also over the menu bar for a full-screen picture).
final class EditorWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

final class ToolbarPanel: NSPanel {
    override var canBecomeKey: Bool { false }
}

/// Owns one editing session: the picture window, the toolbar, and the end (Copy, Save, Send, Esc).
final class EditorController {
    let image: CGImage
    let screenRect: NSRect         // where the picture sits, in the Mac's screen coordinates
    let state = EditorState()
    let canvas: EditorCanvas
    let window: EditorWindow
    let toolbar: ToolbarPanel
    /// A picture reopened from History keeps its session, so it replaces its own entry instead of adding one (0.24).
    var session = UUID()
    /// 0.24: when the picture was taken; names its copy in Pictures › Hand Over history.
    let started = Date()
    /// 0.24: the change count when the picture was last copied; Esc copies again only when something changed since.
    private var lastCopied = 0
    var onClose: () -> Void = {}
    /// Demo and tests save somewhere else than the real folder.
    var saveFolderOverride: URL?
    /// Replaces the message when "Send to iPhone" finds no AMS Hand Over Mac (demo).
    var lastMessage: String?
    private(set) var result: (copied: Bool, savedTo: URL?)?
    private var defaultsObserver: NSObjectProtocol?

    init(image: CGImage, screenRect: NSRect) {
        self.image = image
        self.screenRect = screenRect
        canvas = EditorCanvas(base: image, size: screenRect.size, state: state)
        window = EditorWindow(contentRect: screenRect, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = canvas
        window.level = .floating
        window.hasShadow = true
        window.isReleasedWhenClosed = false
        window.setFrame(screenRect, display: false)

        let host = NSHostingView(rootView: ToolbarView(state: state))
        host.setFrameSize(host.fittingSize)
        toolbar = ToolbarPanel(contentRect: NSRect(origin: .zero, size: host.fittingSize),
                               styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        toolbar.contentView = host
        toolbar.isOpaque = false
        toolbar.backgroundColor = .clear
        toolbar.hasShadow = true
        // One layer above the picture: a click on the picture must never hide the bar (it sits inside a tall area).
        toolbar.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        toolbar.isReleasedWhenClosed = false
        toolbar.hidesOnDeactivate = false

        state.onToolChange = { [weak self] in
            guard let self else { return }
            self.canvas.commitText()
            self.window.invalidateCursorRects(for: self.canvas)
        }
        state.onUndo = { [weak self] in self?.canvas.undoLast() }
        state.onRedo = { [weak self] in self?.canvas.redoLast() }
        state.onCancel = { [weak self] in self?.cancel() }
        state.onDone = { [weak self] in self?.done() }
        state.onChanged = { [weak self] in self?.scheduleRecopy() }
        leaveObservers = [NSApplication.didResignActiveNotification, NSWindow.didResignKeyNotification].map { name in
            NotificationCenter.default.addObserver(forName: name, object: name == NSWindow.didResignKeyNotification ? window : nil, queue: .main) { [weak self] _ in self?.flushCopy() }
        }
        state.onSend = { [weak self] in self?.sendToPhone() }
        state.onSave = { [weak self] in self?.save() }
        state.onSendPhotos = { [weak self] in self?.sendToPhone(toPhotos: true) }
        state.onQuickSend = { [weak self] in self?.quickSend() }
        state.onSetZoom = { [weak self] z in self?.canvas.setZoom(z) }
        state.onSettings = { QuickMarkController.settingsHook() }
        state.onPin = { [weak self] in self?.pin() }
        canvas.onWindowMoved = { [weak self] in if AppSettings.barPlace == nil { self?.placeToolbar() } }
        state.onResetBarPlace = { [weak self] in
            AppSettings.barPlace = nil
            self?.placeToolbar()
        }
        // A switch in Settings (grey keys, buttons) changes the bar's size while it is open.
        defaultsObserver = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.fitToolbar()
        }

        state.dragPayload = { [weak self] in
            guard let self, let png = self.pngData() else { return nil }
            return (png, Flatten.fileName(for: Date()))
        }
    }

    func show() {
        placeToolbar()
        #if DEBUG
        // Picture mode behind his work: no window comes to the front, no keys are taken.
        if CommandLine.arguments.contains("-qmQuiet") { window.orderFrontRegardless(); toolbar.orderFrontRegardless(); return }
        #endif
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(canvas)
        toolbar.orderFront(nil)
    }

    /// The bar's size follows its content (grey keys on or off, buttons shown); the top left corner stays put.
    private func fitToolbar() {
        guard let host = toolbar.contentView else { return }
        let size = host.fittingSize
        guard size != toolbar.frame.size, size.width > 0 else { return }
        let top = toolbar.frame.maxY
        toolbar.setFrame(NSRect(x: toolbar.frame.minX, y: top - size.height, width: size.width, height: size.height), display: true)
        host.setFrameSize(size)
    }

    /// Where the bar was dragged to last time, if that is still on a screen; else below the area, centred;
    /// above it when there is no room below; always inside the screen.
    private func placeToolbar() {
        let size = toolbar.frame.size
        if let p = AppSettings.barPlace,
           NSScreen.screens.contains(where: { $0.visibleFrame.insetBy(dx: -4, dy: -4).contains(NSRect(origin: p, size: size)) }) {
            toolbar.setFrameOrigin(p)
            return
        }
        let screenRect = window.frame   // where the picture is now (Space + drag can move it)
        let screen = NSScreen.screens.first { $0.frame.intersects(screenRect) } ?? NSScreen.main ?? NSScreen.screens[0]
        let vis = screen.visibleFrame
        var x = screenRect.midX - size.width / 2
        x = min(max(x, vis.minX + 4), vis.maxX - size.width - 4)
        var y = screenRect.minY - size.height - 8
        if y < vis.minY + 4 { y = screenRect.maxY + 8 }
        if y + size.height > vis.maxY - 4 { y = max(vis.minY + 4, screenRect.minY + 8) }   // no room either side: inside the area
        toolbar.setFrameOrigin(NSPoint(x: x, y: y))
    }

    // MARK: The picture

    func flatImage() -> CGImage? {
        canvas.commitText()
        guard let flat = MarkDrawing.flatten(base: image, pointSize: screenRect.size, marks: state.marks, crop: state.crop, border: AppSettings.border && !state.beautify) else { return nil }
        return state.beautify ? (MarkDrawing.beautify(flat, background: BeautyBackground.chosen.ns) ?? flat) : flat
    }

    /// Keeps this picture in History, so it reopens later with its marks still editable.
    func remember(_ finished: Data?) {
        guard !state.marks.isEmpty || state.crop != nil || finished != nil else { return }
        History.store(session: session, started: started, base: image, pointSize: screenRect.size, marks: state.marks, crop: state.crop, finished: finished ?? pngData())
    }
    func pngData() -> Data? { flatImage().flatMap(MarkDrawing.pngData) }

    /// Esc. 0.24: with "Copy each picture at once" on, changed marks (or a crop) are copied first, so ⌘V pastes the marked picture.
    /// `copy: false` when a new picture pushes this one away (opening a picture must not change the clipboard).
    func cancel(copy: Bool = true) {
        canvas.commitText()
        if copy, AppSettings.copyAtOnce, lastCopied != state.changeCount, let png = pngData() {
            _ = toClipboard(png)
            remember(png)
        }
        close()
    }

    /// 0.24: a new capture is on the clipboard the moment it shows (Settings: "Copy each picture at once").
    func copyAtOnce() {
        guard AppSettings.copyAtOnce, let png = pngData() else { return }
        guard toClipboard(png) else { return }
        remember(png)
        lastCopied = state.changeCount
        canvas.showTick("Copied")
    }

    /// 0.25.2: with "Copy each picture at once" on, every finished change (a line, an arrow, undo…) is copied again,
    /// so the clipboard always holds the picture as it looks now — not the bare capture.
    private var leaveObservers: [NSObjectProtocol] = []
    private var recopyRound = 0
    func scheduleRecopy() {
        guard AppSettings.copyAtOnce else { return }
        recopyRound += 1
        let round = recopyRound
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self, round == self.recopyRound else { return }
            if self.canvas.isBusy { self.scheduleRecopy(); return }
            self.flushCopy(showTick: true)
        }
    }

    /// 0.26: copy now if anything changed since the last copy. Also runs the moment he leaves the picture
    /// (another app or window comes forward), so ⌘V elsewhere always gets the picture as it looks now.
    func flushCopy(showTick: Bool = false) {
        guard AppSettings.copyAtOnce, window.isVisible else { return }
        canvas.commitText()
        guard lastCopied != state.changeCount, let png = pngData(), toClipboard(png) else { return }
        lastCopied = state.changeCount
        remember(png)
        if showTick { canvas.showTick("Copied") }
    }

    private func toClipboard(_ png: Data, guarding: Bool = true) -> Bool {
        let pb = NSPasteboard.general
        pb.clearContents()
        let item = NSPasteboardItem()
        item.setData(png, forType: .png)
        // 0.26: also TIFF, the kind many Mac apps read first when pasting.
        if let tiff = NSBitmapImageRep(data: png)?.tiffRepresentation { item.setData(tiff, forType: .tiff) }
        let ok = pb.writeObjects([item])
        if ok, guarding { guardClipboard(png, change: pb.changeCount) }
        return ok
    }

    /// 0.28.1: another app can put an OLD clipboard back right after we copy. AMS Text Mate does this after
    /// every mouse drag: it presses ⌘C to read marked text, then restores what was there before — so drawing
    /// a box made Hand Over copy it, and Text Mate at once swapped the bare picture back in.
    /// Half a second after each copy: if the clipboard changed to a different picture, ours goes back once.
    /// Text he copied himself is left alone.
    private func guardClipboard(_ png: Data, change: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self, self.window.isVisible else { return }
            let pb = NSPasteboard.general
            guard pb.changeCount != change, pb.data(forType: .png) != png,
                  pb.types?.contains(.png) == true || pb.types?.contains(.tiff) == true else { return }
            _ = self.toClipboard(png, guarding: false)
        }
    }

    /// Copy: the flattened picture goes on the clipboard (always); (setting) also into the Save folder (Downloads, Quick Mark unless chosen).
    /// The window stays open until Esc.
    @discardableResult
    func done() -> Bool {
        guard let png = pngData() else { return false }
        let ok = toClipboard(png)
        lastCopied = state.changeCount
        var saved: URL?
        if AppSettings.saveToFolder || saveFolderOverride != nil { saved = write(png) }
        remember(png)
        result = (ok, saved)
        state.finished = true
        canvas.showTick("Copied")
        state.copiedRound += 1
        let round = state.copiedRound
        state.justCopied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            if let s = self?.state, s.copiedRound == round { s.justCopied = false }
        }
        if AppSettings.sound { NSSound(named: "Tink")?.play() }
        return ok
    }

    @discardableResult
    private func write(_ png: Data) -> URL? {
        let folder = saveFolderOverride ?? AppSettings.folder
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(Flatten.fileName(for: Date()))
            try png.write(to: url)
            return url
        } catch { NSLog("Quick Mark: could not save the picture: \(error)"); return nil }
    }

    /// The Save button: a PNG in the chosen folder (Downloads, Quick Mark unless changed in Settings).
    func save() {
        guard let png = pngData() else { return }
        remember(png)
        if let url = write(png) { result = (result?.copied ?? false, url); canvas.showTick("Saved in \(AppSettings.folderName)") } else { canvas.showTick("Could not save") }
    }

    /// Hands the picture to the iPhone (Hand Over, in this same app, carries it).
    /// `toPhotos`: the iPhone saves it straight into Photos (the file name says so).
    func sendToPhone(toPhotos: Bool = false) {
        guard let png = pngData() else { return }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("QuickMarkSend", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent((toPhotos ? "ToPhotos-" : "") + Flatten.fileName(for: Date()))
        do { try png.write(to: url) } catch { canvas.showTick("Could not send"); return }
        QuickMarkController.sendHook(url)
        remember(png)
        canvas.showTick(ConnectionWatch.shared.pause != nil ? "Waiting to go to your iPhone" : toPhotos ? "Sent to iPhone Photos" : "Sent to your iPhone")
    }

    /// Opens Messages with the picture for the one quick-send person; he presses Send there.
    func quickSend() {
        guard !QuickSend.address.isEmpty else {
            let a = NSAlert()
            a.messageText = "Who should get it?"
            a.informativeText = "Set the name and the phone number or email in Hand Over Settings, Quick Mark page, \u{201C}Quick send\u{201D}."
            a.runModal()
            return
        }
        guard let png = pngData() else { return }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("QuickMarkSend", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(Flatten.fileName(for: Date()))
        do { try png.write(to: url) } catch { canvas.showTick("Could not send"); return }
        remember(png)
        if !QuickSend.send(url) { canvas.showTick("Messages could not open") }
    }

    /// Pin: the finished picture (as Copy makes it) floats in a small window above all windows. This window stays as it is.
    func pin() {
        guard let flat = flatImage(), let png = MarkDrawing.pngData(flat) else { canvas.showTick("Could not pin"); return }
        remember(png)
        let scale = max(1, CGFloat(image.width) / max(1, screenRect.width))
        let screen = NSScreen.screens.first { $0.frame.intersects(window.frame) } ?? NSScreen.main ?? NSScreen.screens[0]
        PinWindow.open(flat, pointSize: CGSize(width: CGFloat(flat.width) / scale, height: CGFloat(flat.height) / scale), on: screen)
        canvas.showTick("Pinned")
    }

    private func close() {
        canvas.commitText()
        if !state.marks.isEmpty { remember(nil) }
        TipCenter.shared.hide()
        if let o = defaultsObserver { NotificationCenter.default.removeObserver(o); defaultsObserver = nil }
        leaveObservers.forEach { NotificationCenter.default.removeObserver($0) }; leaveObservers = []
        toolbar.orderOut(nil)
        window.orderOut(nil)
        onClose()
    }
}

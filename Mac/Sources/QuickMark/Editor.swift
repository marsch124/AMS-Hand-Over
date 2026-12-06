import SwiftUI
import AppKit
import QuickMarkCore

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
    let session = UUID()
    var onClose: () -> Void = {}
    /// Demo and tests save somewhere else than the real folder.
    var saveFolderOverride: URL?
    /// Replaces the message when "Send to iPhone" finds no AMS Hand Over Mac (demo).
    var lastMessage: String?
    private(set) var result: (copied: Bool, savedTo: URL?)?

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
        toolbar.level = .floating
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
        state.onSend = { [weak self] in self?.sendToPhone() }
        state.onSave = { [weak self] in self?.save() }
        state.dragPayload = { [weak self] in
            guard let self, let png = self.pngData() else { return nil }
            return (png, Flatten.fileName(for: Date()))
        }
    }

    func show() {
        placeToolbar()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(canvas)
        toolbar.orderFront(nil)
    }

    /// Below the area, centred; above it when there is no room below; always inside the screen.
    private func placeToolbar() {
        let screen = NSScreen.screens.first { $0.frame.intersects(screenRect) } ?? NSScreen.main ?? NSScreen.screens[0]
        let vis = screen.visibleFrame
        let size = toolbar.frame.size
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
        return MarkDrawing.flatten(base: image, pointSize: screenRect.size, marks: state.marks, crop: state.crop, border: AppSettings.border)
    }
    func pngData() -> Data? { flatImage().flatMap(MarkDrawing.pngData) }

    func cancel() { close() }

    /// Copy: the flattened picture goes on the clipboard (always); (setting) also into ~/Pictures/Quick Mark/.
    /// The window stays open until Esc.
    @discardableResult
    func done() -> Bool {
        guard let png = pngData() else { return false }
        let pb = NSPasteboard.general
        pb.clearContents()
        let item = NSPasteboardItem()
        item.setData(png, forType: .png)
        let ok = pb.writeObjects([item])
        var saved: URL?
        if AppSettings.saveToFolder || saveFolderOverride != nil { saved = write(png) }
        Recents.store(png, session: session)
        result = (ok, saved)
        state.finished = true
        canvas.showTick("Copied")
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

    /// The Save button: a PNG in Pictures, Quick Mark.
    func save() {
        guard let png = pngData() else { return }
        if let url = write(png) { result = (result?.copied ?? false, url); canvas.showTick("Saved in Pictures, Quick Mark") } else { canvas.showTick("Could not save") }
    }

    /// Hands the picture to the iPhone (Hand Over, in this same app, carries it).
    func sendToPhone() {
        guard let png = pngData() else { return }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("QuickMarkSend", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(Flatten.fileName(for: Date()))
        do { try png.write(to: url) } catch { canvas.showTick("Could not send"); return }
        QuickMarkController.sendHook(url)
        canvas.showTick("Sent to your iPhone")
    }

    private func close() {
        canvas.commitText()
        toolbar.orderOut(nil)
        window.orderOut(nil)
        onClose()
    }
}

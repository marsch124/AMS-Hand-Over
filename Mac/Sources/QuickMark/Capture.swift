import AppKit
import CoreGraphics
import ScreenCaptureKit
import QuickMarkCore

enum CaptureMode { case area, window, text }

/// A window on the screen that can be picked whole (front to back order).
struct PickableWindow {
    let id: CGWindowID
    let rect: NSRect   // Mac screen coordinates (origin bottom left of the main screen)
}

/// The dimmed screen where you drag the rectangle (or click a window).
final class OverlayView: NSView {
    var mode: CaptureMode = .area
    var screenFrame: NSRect = .zero
    var scale: CGFloat = 2
    /// A still picture of this screen, taken the moment the key was pressed (before the dimming shows).
    /// It is drawn under the dimming and the picture is cut from it, so a pop-up menu or list that closes stays in the picture (as with ⌘⇧4).
    var snapshot: CGImage? { didSet { frozen = snapshot.map { NSImage(cgImage: $0, size: bounds.size) } } }
    private var frozen: NSImage?
    var windows: [PickableWindow] = []
    var onPick: (NSRect) -> Void = { _ in }            // area, in this view's coordinates
    var onPickWindow: (PickableWindow) -> Void = { _ in }
    var onCancel: () -> Void = {}
    var start: NSPoint?
    var current: NSPoint?
    var mouse: NSPoint?
    var hover: PickableWindow?
    /// Space held while dragging: the whole frame moves instead of being resized (as the Mac's own screenshot does).
    private var spaceDown = false

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: CaptureCursor.for(mode)) }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self, userInfo: nil))
    }

    var selection: NSRect? {
        guard let s = start, let c = current else { return nil }
        return NSRect(x: min(s.x, c.x), y: min(s.y, c.y), width: abs(c.x - s.x), height: abs(c.y - s.y))
    }

    var hint: String {
        switch mode {
        case .area: return "Drag over the area to mark. Space moves the frame. Esc cancels."
        case .window: return "Click a window to take it whole. Esc cancels."
        case .text: return "Drag over the text to read. Space moves the frame. Esc cancels."
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        // The frozen screen, so what you see is what you get even when a pop-up closes underneath.
        // Only the part that changed is copied, so moving the pointer stays quick on big screens.
        frozen?.draw(in: dirtyRect, from: dirtyRect, operation: .copy, fraction: 1)
        let dim = NSBezierPath(rect: bounds)
        var clear: NSRect?
        if mode == .window, let h = hover { clear = h.rect.offsetBy(dx: -screenFrame.minX, dy: -screenFrame.minY) }
        else if let sel = selection { clear = sel }
        if let c = clear { dim.append(NSBezierPath(rect: c)); dim.windingRule = .evenOdd }
        NSColor.black.withAlphaComponent(0.35).setFill()
        dim.fill()
        // A fully see-through hole lets the click fall through to the app underneath (the dimming then stays and Esc is lost).
        // A fill nobody can see keeps the click here.
        if mode == .window, let c = clear {
            NSColor.white.withAlphaComponent(0.02).setFill()
            NSBezierPath(rect: c).fill()
        }

        if AppSettings.aidCrosshair, let m = mouse {
            NSColor.white.withAlphaComponent(0.6).setStroke()
            let p = NSBezierPath()
            p.lineWidth = 0.5
            p.move(to: NSPoint(x: 0, y: m.y)); p.line(to: NSPoint(x: bounds.maxX, y: m.y))
            p.move(to: NSPoint(x: m.x, y: 0)); p.line(to: NSPoint(x: m.x, y: bounds.maxY))
            p.stroke()
        }
        if let c = clear {
            (mode == .window ? QMPalette.appNS : NSColor.white).setStroke()
            let edge = NSBezierPath(rect: c)
            edge.lineWidth = mode == .window ? 3 : 1
            edge.stroke()
            if AppSettings.aidSize { label("\(Int((c.width * scale).rounded())) × \(Int((c.height * scale).rounded())) px", near: c) }
        } else {
            let text = hint
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15, weight: .medium), .foregroundColor: NSColor.white]
            let size = (text as NSString).size(withAttributes: attrs)
            (text as NSString).draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY), withAttributes: attrs)
        }
        if AppSettings.aidMagnifier, let m = mouse, let snap = snapshot { drawMagnifier(at: m, snap) }
    }

    private func label(_ text: String, near sel: NSRect) {
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium), .foregroundColor: NSColor.white]
        let size = (text as NSString).size(withAttributes: attrs)
        let box = NSRect(x: sel.minX, y: max(sel.minY - size.height - 8, 2), width: size.width + 10, height: size.height + 4)
        NSColor.black.withAlphaComponent(0.7).setFill()
        NSBezierPath(roundedRect: box, xRadius: 4, yRadius: 4).fill()
        (text as NSString).draw(at: NSPoint(x: box.minX + 5, y: box.minY + 2), withAttributes: attrs)
    }

    /// A round loupe next to the pointer: 24 × 24 points, shown 4 × bigger, with a small cross in the middle.
    private func drawMagnifier(at m: NSPoint, _ snap: CGImage) {
        let span: CGFloat = 24, size: CGFloat = 96
        let crop = CGRect(x: (m.x - span / 2) * scale, y: (bounds.height - m.y - span / 2) * scale, width: span * scale, height: span * scale)
        guard let part = snap.cropping(to: crop.integral) else { return }
        var origin = NSPoint(x: m.x + 22, y: m.y - size - 22)
        if origin.x + size > bounds.maxX { origin.x = m.x - size - 22 }
        if origin.y < 0 { origin.y = m.y + 22 }
        let r = NSRect(origin: origin, size: NSSize(width: size, height: size))
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(ovalIn: r).addClip()
        NSGraphicsContext.current?.imageInterpolation = .none
        NSImage(cgImage: part, size: NSSize(width: span, height: span)).draw(in: r)
        NSGraphicsContext.restoreGraphicsState()
        NSColor.white.setStroke()
        let ring = NSBezierPath(ovalIn: r); ring.lineWidth = 2; ring.stroke()
        NSColor.black.withAlphaComponent(0.6).setStroke()
        let cross = NSBezierPath()
        cross.move(to: NSPoint(x: r.midX - 6, y: r.midY)); cross.line(to: NSPoint(x: r.midX + 6, y: r.midY))
        cross.move(to: NSPoint(x: r.midX, y: r.midY - 6)); cross.line(to: NSPoint(x: r.midX, y: r.midY + 6))
        cross.lineWidth = 1; cross.stroke()
    }

    private func windowAt(_ global: NSPoint) -> PickableWindow? { windows.first { $0.rect.contains(global) } }

    /// Cursor areas work only for the app in front, and Hand Over stays behind: set the cursor by hand.
    private func setCursor() { CaptureCursor.for(mode).set() }

    override func mouseMoved(with event: NSEvent) {
        setCursor()
        mouse = convert(event.locationInWindow, from: nil)
        if mode == .window { hover = windowAt(NSEvent.mouseLocation) }
        needsDisplay = true
    }
    override func mouseDown(with event: NSEvent) {
        setCursor()
        if mode == .window { return }
        start = convert(event.locationInWindow, from: nil)
        mouse = start
        current = start
        needsDisplay = true
    }
    /// Space is read from the keyboard itself too: the dimmed screen does not take the keyboard from the app in front.
    private var spaceHeld: Bool { spaceDown || (mode != .window && start != nil && CGEventSource.keyState(.combinedSessionState, key: 49)) }

    override func mouseDragged(with event: NSEvent) {
        let now = convert(event.locationInWindow, from: nil)
        if spaceHeld, let sel = selection, let s = start, let c = current, let last = mouse {
            // The frame keeps its size and stays on this screen.
            let moved = CaptureRules.movedFrame(sel, by: CGSize(width: now.x - last.x, height: now.y - last.y), within: bounds)
            let dx = moved.minX - sel.minX, dy = moved.minY - sel.minY
            start = NSPoint(x: s.x + dx, y: s.y + dy)
            current = NSPoint(x: c.x + dx, y: c.y + dy)
            mouse = now
        } else {
            mouse = now
            current = now
        }
        needsDisplay = true
    }
    override func mouseUp(with event: NSEvent) {
        if mode == .window {
            if let w = windowAt(NSEvent.mouseLocation) { onPickWindow(w) } else { onCancel() }
            return
        }
        if !spaceHeld { current = convert(event.locationInWindow, from: nil) }
        spaceDown = false
        if let sel = selection, sel.width >= 5, sel.height >= 5 { onPick(sel) } else { onCancel() }
    }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onCancel() }
        else if event.keyCode == 49, mode != .window, start != nil { spaceDown = true }
        else { super.keyDown(with: event) }
    }
    override func keyUp(with event: NSEvent) {
        if event.keyCode == 49 { spaceDown = false } else { super.keyUp(with: event) }
    }
}

/// A panel that never brings Hand Over to the front, so the app in front keeps its open menus and pop-up lists.
final class OverlayWindow: NSPanel {
    override var canBecomeKey: Bool { true }
}

enum ScreenAccess {
    static var allowed: Bool { CGPreflightScreenCaptureAccess() }

    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Plain words when the Mac does not let the app see the screen.
    static func explain() {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "AMS Hand Over Mac cannot see the screen yet"
        alert.informativeText = "The Mac must allow it once. Open System Settings, Privacy & Security, Screen & System Audio Recording, and switch on AMS Hand Over Mac. Then quit AMS Hand Over Mac from its menu bar symbol, open it again and press the key again."
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn { openSettings() }
    }
}

/// Dim the screen, let the user drag a rectangle (or click a window), take the picture of it.
final class CaptureController {
    private var windows: [OverlayWindow] = []
    var onCaptured: (CGImage, NSRect) -> Void = { _, _ in }
    var onTextCaptured: (CGImage, NSRect) -> Void = { _, _ in }
    var busy: Bool { !windows.isEmpty }
    private var starting = false
    private var escape: EscapeHotKey?
    /// When set, the next dragged area goes here instead of being captured (used by timer, scrolling and recording).
    var pickHandler: ((NSRect) -> Void)?
    lazy var extras = CaptureExtras(owner: self)

    // MARK: Starting

    func begin(_ mode: CaptureMode) {
        guard !busy, !starting else { return }
        guard checkAccess() else { return }
        starting = true
        // Hand Over is NOT brought to the front: that would close the other app's open menu or pop-up list.
        // A still picture of each screen comes first, before anything is shown; the area is cut from it.
        let screens = NSScreen.screens
        let pickable = mode == .window ? Self.pickableWindows() : []
        var snaps: [Int: CGImage] = [:]
        let group = DispatchGroup()
        for (i, s) in screens.enumerated() {
            group.enter()
            Self.grab(s.frame) { img in snaps[i] = img; group.leave() }
        }
        group.notify(queue: .main) { self.showOverlays(mode, snaps, pickable) }
    }

    /// The part of a frozen screen picture under `rect` (Mac screen coordinates), or nil if it is not all on that screen.
    static func cut(_ snap: CGImage, screenFrame: NSRect, rect: NSRect) -> CGImage? {
        let r = CaptureRules.pixelRect(of: rect, inScreen: screenFrame, imageWidth: snap.width, imageHeight: snap.height)
        guard let r else { return nil }
        return snap.cropping(to: r)
    }

    private func checkAccess() -> Bool {
        if ScreenAccess.allowed { return true }
        _ = CGRequestScreenCaptureAccess()   // puts the app in the Mac's list
        ScreenAccess.explain()
        return false
    }

    private func showOverlays(_ mode: CaptureMode, _ snaps: [Int: CGImage], _ pickable: [PickableWindow]) {
        starting = false
        let mouse = NSEvent.mouseLocation
        for (i, screen) in NSScreen.screens.enumerated() {
            let w = Self.makeOverlayWindow(screen.frame)
            let v = OverlayView(frame: NSRect(origin: .zero, size: screen.frame.size))
            v.mode = mode
            v.screenFrame = screen.frame
            v.scale = screen.backingScaleFactor
            v.snapshot = snaps[i]
            v.windows = pickable
            v.onCancel = { [weak self] in self?.pickHandler = nil; self?.end() }
            v.onPick = { [weak self, weak w, weak v] sel in
                guard let self, let w, let v else { return }
                let global = w.convertToScreen(v.convert(sel, to: nil))
                self.end()
                if let h = self.pickHandler {
                    self.pickHandler = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { h(global) }
                    return
                }
                // Cut from the still picture taken when the key was pressed, so a closed pop-up is still in it.
                if let snap = v.snapshot, let part = Self.cut(snap, screenFrame: v.screenFrame, rect: global) {
                    if mode != .text { AppSettings.lastArea = global }
                    if mode == .text { self.onTextCaptured(part, global) } else { self.onCaptured(part, global) }
                    return
                }
                // No still picture: a moment for the dimming to leave the screen, then a fresh picture.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self.capture(global, mode: mode) }
            }
            v.onPickWindow = { [weak self] win in
                guard let self else { return }
                self.end()
                self.captureWindow(win)
            }
            w.contentView = v
            windows.append(w)
            w.orderFrontRegardless()
            if NSMouseInRect(mouse, screen.frame, false) { w.makeKeyAndOrderFront(nil); w.makeFirstResponder(v) }
        }
        // Esc gets you out even when another app has the keyboard.
        escape = EscapeHotKey { [weak self] in
            guard let self, self.busy else { return }
            self.pickHandler = nil
            self.end()
        }
    }

    func end() {
        escape = nil
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
    }

    #if DEBUG
    /// Launch argument -qmHitCheck: a small dimmed window with a framed "window" in it, built the same way as the real one.
    /// Says whether a click in the frame would reach it (and not the app underneath) and whether Esc could be taken, then quits.
    static func hitCheck() {
        let vis = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let frame = NSRect(x: vis.maxX - 170, y: vis.minY + 10, width: 160, height: 120)
        let w = makeOverlayWindow(frame)
        let v = OverlayView(frame: NSRect(origin: .zero, size: frame.size))
        v.mode = .window
        v.screenFrame = frame
        let inner = PickableWindow(id: 0, rect: frame.insetBy(dx: 30, dy: 25))
        v.windows = [inner]
        v.hover = inner
        w.contentView = v
        w.orderFrontRegardless()
        let esc = EscapeHotKey {}
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            let hit = NSWindow.windowNumber(at: NSPoint(x: frame.midX, y: frame.midY), belowWindowWithWindowNumber: 0)
            print("qmHitCheck click in framed window reaches the dimmed screen: \(hit == w.windowNumber)")
            print("qmHitCheck Esc for the whole Mac taken: \(esc.registered)")
            exit(0)
        }
    }
    #endif

    /// The see-through window that dims one screen.
    static func makeOverlayWindow(_ frame: NSRect) -> OverlayWindow {
        let w = OverlayWindow(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        w.setFrame(frame, display: false)
        w.hidesOnDeactivate = false
        w.becomesKeyOnlyIfNeeded = false
        w.isFloatingPanel = true
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        w.level = .screenSaver
        w.isOpaque = false
        w.backgroundColor = .clear
        w.hasShadow = false
        w.isReleasedWhenClosed = false
        w.acceptsMouseMovedEvents = true
        // Said out loud, this switches off the Mac's habit of passing clicks through see-through parts.
        w.ignoresMouseEvents = false
        return w
    }

    /// The whole screen the pointer is on.
    func captureFullScreen() {
        guard !busy, checkAccess() else { return }
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens[0]
        capture(screen.frame, mode: .area)
    }

    /// The same area as last time.
    func repeatLast() {
        guard !busy, checkAccess() else { return }
        guard let r = AppSettings.lastArea else { NSSound.beep(); return }
        capture(r, mode: .area)
    }

    // MARK: Taking the picture

    /// `rect` is in the Mac's screen coordinates (origin bottom left of the main screen).
    func capture(_ rect: NSRect, mode: CaptureMode) {
        if mode != .text { AppSettings.lastArea = rect }
        Self.grab(rect) { [weak self] image in
            guard let self else { return }
            guard let image else { ScreenAccess.explain(); return }
            if mode == .text { self.onTextCaptured(image, rect) } else { self.onCaptured(image, rect) }
        }
    }

    /// The windows on the screen, front to back, as the pointer can pick them. This app's own windows are left out.
    static func pickableWindows() -> [PickableWindow] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return [] }
        let mainHeight = NSScreen.screens.first?.frame.height ?? 0
        let me = ProcessInfo.processInfo.processIdentifier
        return list.compactMap { d in
            guard (d[kCGWindowLayer as String] as? Int) == 0,
                  (d[kCGWindowOwnerPID as String] as? Int32) != me,
                  (d[kCGWindowAlpha as String] as? Double ?? 1) > 0.05,
                  let id = d[kCGWindowNumber as String] as? UInt32,
                  let b = d[kCGWindowBounds as String] as? [String: CGFloat],
                  let x = b["X"], let y = b["Y"], let w = b["Width"], let h = b["Height"], w >= 40, h >= 30 else { return nil }
            return PickableWindow(id: id, rect: NSRect(x: x, y: mainHeight - y - h, width: w, height: h))
        }
    }

    func captureWindow(_ win: PickableWindow) {
        let scale = NSScreen.screens.first { $0.frame.intersects(win.rect) }?.backingScaleFactor ?? 2
        AppSettings.lastArea = win.rect
        Task {
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                guard let w = content.windows.first(where: { $0.windowID == win.id }) else { await MainActor.run { ScreenAccess.explain() }; return }
                let filter = SCContentFilter(desktopIndependentWindow: w)
                let config = SCStreamConfiguration()
                // 0.32: ask for the window's own size, so the Mac does not fit it into a bigger frame (see-through space below).
                let size = w.frame.size.width > 0 ? w.frame.size : win.rect.size
                let rect = NSRect(x: win.rect.minX, y: win.rect.maxY - size.height, width: size.width, height: size.height)
                config.width = Int((size.width * scale).rounded())
                config.height = Int((size.height * scale).rounded())
                config.showsCursor = false
                config.ignoreShadowsSingleWindow = true
                let raw = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
                let (image, kept) = Self.trimSeeThrough(raw, rect: rect)
                await MainActor.run { self.onCaptured(image, kept) }
            } catch {
                NSLog("Quick Mark: window capture failed: \(error)")
                await MainActor.run { ScreenAccess.explain() }
            }
        }
    }

    /// 0.32: cuts see-through space off the edges of a window picture, and moves the screen rectangle to match.
    static func trimSeeThrough(_ img: CGImage, rect: NSRect) -> (CGImage, NSRect) {
        let w = img.width, h = img.height
        var alpha = [UInt8](repeating: 0, count: w * h)
        let ok = alpha.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return false }
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok, let kept = WindowTrim.contentBounds(alpha: alpha, width: w, height: h),
              kept.size != CGSize(width: w, height: h), let cut = img.cropping(to: kept) else { return (img, rect) }
        return (cut, WindowTrim.trimmedRect(rect, imageWidth: w, imageHeight: h, kept: kept))
    }

    /// The picture of a screen area, as sharp as the screen (Retina pixels), with no cursor.
    static func grab(_ rect: NSRect, completion: @escaping (CGImage?) -> Void) {
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(NSPoint(x: rect.midX, y: rect.midY), $0.frame, false) }),
              let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else {
            completion(nil); return
        }
        let scale = screen.backingScaleFactor
        // Inside the display, from its top left corner.
        let local = CGRect(x: rect.minX - screen.frame.minX, y: screen.frame.maxY - rect.maxY, width: rect.width, height: rect.height)
        Task {
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                guard let display = content.displays.first(where: { $0.displayID == number }) else { completion(nil); return }
                let filter = SCContentFilter(display: display, excludingWindows: [])
                let config = SCStreamConfiguration()
                config.sourceRect = local
                config.width = Int((rect.width * scale).rounded())
                config.height = Int((rect.height * scale).rounded())
                config.showsCursor = false
                let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
                await MainActor.run { completion(image) }
            } catch {
                NSLog("Quick Mark: capture failed: \(error)")
                await MainActor.run { completion(nil) }
            }
        }
    }
}


/// Capture cursors: a thin crosshair (exact spot) with a small badge that says what is taken —
/// a text sign, a window, or a dashed area. Window mode is the badge alone, centred.
enum CaptureCursor {
    /// 0.47: how far the green sign sits from the cross, in cm (Settings › Quick Mark); 0.5–4, default 2.
    static let pointerKey = "pointer.cm"
    static var pointerCm: Double { let v = UserDefaults.standard.double(forKey: pointerKey); return v >= 0.5 ? min(v, 4) : 2 }
    private static var cache: [String: NSCursor] = [:]
    static func `for`(_ mode: CaptureMode) -> NSCursor {
        let cm = pointerCm
        let key = "\(mode)-\(cm)"
        if let c = cache[key] { return c }
        let symbol: String
        switch mode { case .area: symbol = "rectangle.dashed"; case .window: symbol = "macwindow"; case .text: symbol = "character.cursor.ibeam" }
        // 0.46: the green badge sits about 2 cm (56 pt) down and right of the exact spot, out of the way (his ask, 21 Dec 2026).
        let away = CGFloat(cm * 28.35 / 1.4142).rounded()   // diagonal distance in points (1 cm = 28.35 pt)
        let spot: CGFloat = 24, side = spot + away + 30
        let cx = spot, cy = side - spot                       // the exact spot (image y runs upward)
        let img = NSImage(size: NSSize(width: side, height: side), flipped: false) { _ in
            func stroke(_ path: NSBezierPath, _ c: NSColor, _ w: CGFloat) { c.setStroke(); path.lineWidth = w; path.lineCapStyle = .round; path.stroke() }
            let cfg = NSImage.SymbolConfiguration(pointSize: mode == .window ? 18 : 14, weight: .semibold).applying(.init(paletteColors: [.white]))
            let sym = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(cfg)
            let cross = NSBezierPath()
            cross.move(to: NSPoint(x: cx, y: cy - 9)); cross.line(to: NSPoint(x: cx, y: cy + 9))
            cross.move(to: NSPoint(x: cx - 9, y: cy)); cross.line(to: NSPoint(x: cx + 9, y: cy))
            stroke(cross, .white, 3); stroke(cross, .black, 1.2)
            if let sym {
                let sz = sym.size
                let r = NSRect(x: cx + away - sz.width / 2, y: cy - away - sz.height / 2, width: sz.width, height: sz.height)
                let pill = NSBezierPath(roundedRect: r.insetBy(dx: -4, dy: -3), xRadius: 6, yRadius: 6)
                NSColor(srgbRed: 0.16, green: 0.62, blue: 0.33, alpha: 1).setFill(); pill.fill()   // fixed green: the cursor is cached, so no day/night colour
                sym.draw(in: r)
            }
            return true
        }
        let c = NSCursor(image: img, hotSpot: NSPoint(x: spot, y: spot))
        cache[key] = c
        return c
    }
}

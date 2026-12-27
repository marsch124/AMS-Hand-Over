import AppKit
import CoreGraphics
import ScreenCaptureKit
import HandOverCore

// Timer capture, scrolling capture and area recording. New code; the normal capture path is untouched.

extension CaptureController {
    /// Countdown, then capture. Area: drag first, then count, then take that area.
    func beginTimed(seconds: Int, mode: CaptureMode) { extras.beginTimed(seconds: seconds, mode: mode) }
    /// Countdown, then the whole screen the pointer is on.
    func beginTimedFullScreen(seconds: Int) { extras.beginTimedFullScreen(seconds: seconds) }
    /// Drag an area, then scroll it yourself; Done delivers one tall picture through onCaptured.
    func beginScrolling() { extras.beginScrolling() }
    /// Drag an area, then record it to ~/Movies/Hand Over/Recording <date>.mp4.
    func beginRecording() { extras.beginRecording() }
    var isRecording: Bool { extras.isRecording }
    func stopRecording() { extras.stopRecording() }
}

// MARK: - Small floating panel

/// A floating panel that can take the keyboard (so Esc closes it).
private final class KeyableFloatingPanel: NSPanel {
    var onEscape: () -> Void = {}
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onEscape() }
}

private func makeFloatingPanel(_ content: NSView, size: NSSize, keyable: Bool = false) -> NSPanel {
    let p: NSPanel = keyable
        ? KeyableFloatingPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        : NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    p.level = .screenSaver
    p.isOpaque = false
    p.backgroundColor = .clear
    p.hasShadow = true
    p.isReleasedWhenClosed = false
    p.hidesOnDeactivate = false
    p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    let fx = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
    fx.material = .hudWindow
    fx.blendingMode = .behindWindow
    fx.state = .active
    fx.wantsLayer = true
    fx.layer?.cornerRadius = 14
    fx.layer?.masksToBounds = true
    content.frame = fx.bounds
    content.autoresizingMask = [.width, .height]
    fx.addSubview(content)
    p.contentView = fx
    return p
}

private func screenFor(_ rect: NSRect) -> NSScreen {
    let mid = NSPoint(x: rect.midX, y: rect.midY)
    return NSScreen.screens.first { NSMouseInRect(mid, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens[0]
}

/// A spot for the panel that does not cover the area: below, above, else inside at the top.
private func panelOrigin(size: NSSize, near rect: NSRect) -> NSPoint {
    let vis = screenFor(rect).visibleFrame
    let x = min(max(rect.midX - size.width / 2, vis.minX + 6), vis.maxX - size.width - 6)
    if rect.minY - size.height - 10 >= vis.minY { return NSPoint(x: x, y: rect.minY - size.height - 10) }
    if rect.maxY + size.height + 10 <= vis.maxY { return NSPoint(x: x, y: rect.maxY + 10) }
    return NSPoint(x: x, y: max(rect.maxY - size.height - 10, vis.minY))
}

private func label(_ text: String, size: CGFloat, weight: NSFont.Weight = .medium) -> NSTextField {
    let t = NSTextField(labelWithString: text)
    t.font = .systemFont(ofSize: size, weight: weight)
    t.textColor = .labelColor
    return t
}

private func button(_ title: String, symbol: String, tint: NSColor, target: AnyObject, action: Selector) -> NSButton {
    let b = NSButton(title: title, target: target, action: action)
    b.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
    b.imagePosition = .imageLeading
    b.bezelStyle = .rounded
    b.bezelColor = tint
    b.contentTintColor = .white
    b.attributedTitle = NSAttributedString(string: title, attributes: [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 13, weight: .semibold)])
    return b
}

// MARK: - The worker

final class CaptureExtras: NSObject, SCStreamDelegate, SCRecordingOutputDelegate {
    private weak var owner: CaptureController?
    init(owner: CaptureController) { self.owner = owner }

    // Timer
    private var countdownPanel: NSPanel?
    private var counting = false

    // Scrolling
    private var scrollPanel: NSPanel?
    private var scrollDone = false
    private var scrollCancelled = false
    private var scrollActive = false
    private var keyMonitors: [Any] = []

    // Recording
    private var recPanel: NSPanel?
    private var recStream: SCStream?
    private var recOutput: Any?
    private var recURL: URL?
    private var recTimer: Timer?
    private var recStarted = Date()
    private var recTimeLabel: NSTextField?
    private var recRevealed = false
    private var recRect = NSRect.zero
    private var savedPanel: NSPanel?
    private var savedStatus: NSTextField?
    private(set) var isRecording = false

    private var idle: Bool { !(owner?.busy ?? false) && !counting && !scrollActive && !isRecording }

    private func allowed() -> Bool {
        if ScreenAccess.allowed { return true }
        _ = CGRequestScreenCaptureAccess()
        ScreenAccess.explain()
        return false
    }

    // MARK: Timer capture

    func beginTimed(seconds: Int, mode: CaptureMode) {
        guard let owner, idle, allowed() else { return }
        let n = max(1, seconds)
        if mode == .area {
            owner.pickHandler = { [weak self] rect in
                self?.countdown(n) { [weak self] in self?.owner?.capture(rect, mode: .area) }
            }
            owner.begin(.area)
        } else {
            countdown(n) { [weak self] in self?.owner?.begin(mode) }
        }
    }

    func beginTimedFullScreen(seconds: Int) {
        guard let owner, idle, allowed() else { return }
        countdown(max(1, seconds)) { [weak self] in self?.owner?.captureFullScreen() }
    }

    private func countdown(_ seconds: Int, then done: @escaping () -> Void) {
        counting = true
        let number = label("\(seconds)", size: 64, weight: .bold)
        number.alignment = .center
        number.textColor = QMPalette.appNS
        let box = NSView()
        box.addSubview(number)
        let size = NSSize(width: 110, height: 100)
        number.frame = NSRect(x: 0, y: 14, width: size.width, height: 76)
        let panel = makeFloatingPanel(box, size: size)
        let m = NSEvent.mouseLocation
        let vis = screenFor(NSRect(x: m.x, y: m.y, width: 1, height: 1)).visibleFrame
        panel.setFrameOrigin(NSPoint(x: min(max(m.x + 24, vis.minX), vis.maxX - size.width), y: min(max(m.y - size.height - 24, vis.minY), vis.maxY - size.height)))
        panel.orderFrontRegardless()
        countdownPanel = panel
        var left = seconds
        func tick() {
            if left <= 0 {
                panel.orderOut(nil)
                countdownPanel = nil
                // A moment for the panel to leave the screen.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.counting = false; done() }
                return
            }
            number.stringValue = "\(left)"
            left -= 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { tick() }
        }
        tick()
    }

    // MARK: Scrolling capture

    func beginScrolling() {
        guard let owner, idle, allowed() else { return }
        owner.pickHandler = { [weak self] rect in self?.startScrolling(rect) }
        owner.begin(.area)
    }

    private func startScrolling(_ rect: NSRect) {
        scrollActive = true
        scrollDone = false
        scrollCancelled = false
        let row = NSStackView()
        row.orientation = .horizontal
        row.spacing = 10
        row.edgeInsets = NSEdgeInsets(top: 8, left: 14, bottom: 8, right: 10)
        let icon = NSImageView(image: NSImage(systemSymbolName: "arrow.up.and.down.text.horizontal", accessibilityDescription: nil) ?? NSImage())
        icon.contentTintColor = QMPalette.appNS
        row.addArrangedSubview(icon)
        row.addArrangedSubview(label("Scroll slowly, then press Done", size: 13))
        row.addArrangedSubview(button("Done", symbol: "checkmark", tint: QMPalette.appNS, target: self, action: #selector(scrollDonePressed)))
        let size = NSSize(width: 320, height: 44)
        let panel = makeFloatingPanel(row, size: size)
        panel.setFrameOrigin(panelOrigin(size: size, near: rect))
        panel.orderFrontRegardless()
        scrollPanel = panel
        let handler: (NSEvent) -> Void = { [weak self] e in if e.keyCode == 53 { self?.scrollCancelled = true } }
        if let g = NSEvent.addGlobalMonitorForEvents(matching: .keyDown, handler: handler) { keyMonitors.append(g) }
        if let l = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { e in handler(e); return e }) { keyMonitors.append(l) }

        Task { @MainActor in
            await self.runScrolling(rect)
        }
    }

    @objc private func scrollDonePressed() { scrollDone = true }

    private func endScrollingUI() {
        scrollPanel?.orderOut(nil)
        scrollPanel = nil
        keyMonitors.forEach { NSEvent.removeMonitor($0) }
        keyMonitors.removeAll()
        scrollActive = false
    }

    @MainActor
    private func runScrolling(_ rect: NSRect) async {
        let screen = screenFor(rect)
        let scale = screen.backingScaleFactor
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else { endScrollingUI(); return }
        let stitcher = Stitcher(maxRows: 20000)
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            guard let display = content.displays.first(where: { $0.displayID == number }) else { endScrollingUI(); ScreenAccess.explain(); return }
            let mine = scrollPanel.flatMap { p in content.windows.first { $0.windowID == CGWindowID(p.windowNumber) } }
            let filter = SCContentFilter(display: display, excludingWindows: mine.map { [$0] } ?? [])
            let config = SCStreamConfiguration()
            config.sourceRect = CGRect(x: rect.minX - screen.frame.minX, y: screen.frame.maxY - rect.maxY, width: rect.width, height: rect.height)
            config.width = Int((rect.width * scale).rounded())
            config.height = Int((rect.height * scale).rounded())
            config.showsCursor = false
            while !scrollDone && !scrollCancelled && !stitcher.full {
                if let img = try? await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) { stitcher.add(img) }
                try? await Task.sleep(nanoseconds: 150_000_000)
            }
        } catch {
            NSLog("Quick Mark: scrolling capture failed: \(error)")
            endScrollingUI()
            ScreenAccess.explain()
            return
        }
        let cancelled = scrollCancelled
        endScrollingUI()
        guard !cancelled, let image = stitcher.image() else { return }
        // Centre it on the screen, scaled to fit.
        let vis = screen.visibleFrame
        var w = CGFloat(image.width) / scale, h = CGFloat(image.height) / scale
        let k = min(1, vis.width * 0.9 / w, vis.height * 0.9 / h)
        w *= k; h *= k
        let r = NSRect(x: vis.midX - w / 2, y: vis.midY - h / 2, width: w, height: h)
        owner?.onCaptured(image, r)
    }

    // MARK: Recording

    func beginRecording() {
        guard let owner, idle, allowed() else { return }
        owner.pickHandler = { [weak self] rect in self?.startRecording(rect) }
        owner.begin(.area)
    }

    private static func moviesFolder() -> URL {
        // The real home folder (the sandbox container would be the default).
        let home = getpwuid(getuid()).map { String(cString: $0.pointee.pw_dir) } ?? NSHomeDirectory()
        return URL(fileURLWithPath: home).appendingPathComponent("Movies/Hand Over", isDirectory: true)
    }

    private func startRecording(_ rect: NSRect) {
        isRecording = true
        recRevealed = false
        recRect = rect
        closeSavedPanel()
        let screen = screenFor(rect)
        let scale = screen.backingScaleFactor
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else { isRecording = false; return }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        let folder = Self.moviesFolder()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("Recording \(f.string(from: Date())).mp4")
        recURL = url

        let size = NSSize(width: 250, height: 44)
        let dot = NSImageView(image: NSImage(systemSymbolName: "circle.fill", accessibilityDescription: nil) ?? NSImage())
        dot.contentTintColor = .systemRed
        let time = label("0:00", size: 15)
        time.font = .monospacedDigitSystemFont(ofSize: 15, weight: .medium)
        recTimeLabel = time
        let row = NSStackView(views: [dot, time, NSView(), button("Stop", symbol: "stop.fill", tint: .systemRed, target: self, action: #selector(stopPressed))])
        row.orientation = .horizontal
        row.spacing = 10
        row.edgeInsets = NSEdgeInsets(top: 8, left: 14, bottom: 8, right: 10)
        let panel = makeFloatingPanel(row, size: size)
        panel.setFrameOrigin(panelOrigin(size: size, near: rect))
        panel.orderFrontRegardless()
        recPanel = panel
        recStarted = Date()
        recTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            let s = Int(Date().timeIntervalSince(self.recStarted))
            self.recTimeLabel?.stringValue = String(format: "%d:%02d", s / 60, s % 60)
        }

        Task { @MainActor in
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                guard let display = content.displays.first(where: { $0.displayID == number }) else { throw CocoaError(.fileNoSuchFile) }
                let mine = content.windows.first { $0.windowID == CGWindowID(panel.windowNumber) }
                let filter = SCContentFilter(display: display, excludingWindows: mine.map { [$0] } ?? [])
                let config = SCStreamConfiguration()
                config.sourceRect = CGRect(x: rect.minX - screen.frame.minX, y: screen.frame.maxY - rect.maxY, width: rect.width, height: rect.height)
                config.width = max(2, Int((rect.width * scale).rounded()) / 2 * 2)
                config.height = max(2, Int((rect.height * scale).rounded()) / 2 * 2)
                config.showsCursor = true
                config.minimumFrameInterval = CMTime(value: 1, timescale: 30)
                let stream = SCStream(filter: filter, configuration: config, delegate: self)
                let rc = SCRecordingOutputConfiguration()
                rc.outputURL = url
                rc.outputFileType = .mp4
                rc.videoCodecType = .h264
                let out = SCRecordingOutput(configuration: rc, delegate: self)
                try stream.addRecordingOutput(out)
                recOutput = out
                recStream = stream
                try await stream.startCapture()
            } catch {
                NSLog("Quick Mark: recording failed: \(error)")
                cleanupRecording()
                ScreenAccess.explain()
            }
        }
    }

    @objc private func stopPressed() { stopRecording() }

    func stopRecording() {
        guard isRecording, let stream = recStream else { return }
        recPanel?.orderOut(nil)
        recTimer?.invalidate()
        recTimer = nil
        Task { @MainActor in
            try? await stream.stopCapture()
            // The file is closed when the delegate says so; this is the fallback.
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            self.revealRecording()
            self.cleanupRecording()
        }
    }

    private func revealRecording() {
        guard !recRevealed, let url = recURL else { return }
        recRevealed = true
        if FileManager.default.fileExists(atPath: url.path) { showSavedPanel(url) }
    }

    // MARK: "Recording saved" panel (0.21)

    private func closeSavedPanel() {
        savedPanel?.orderOut(nil)
        savedPanel = nil
        savedStatus = nil
    }

    private func showSavedPanel(_ url: URL) {
        closeSavedPanel()
        let tick = NSImageView(image: NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil) ?? NSImage())
        tick.contentTintColor = .systemGreen
        let title = label("Recording saved", size: 15)
        let titleRow = NSStackView(views: [tick, title])
        titleRow.orientation = .horizontal
        titleRow.spacing = 6
        let name = label(url.lastPathComponent, size: 12, weight: .regular)
        name.textColor = .secondaryLabelColor
        name.lineBreakMode = .byTruncatingMiddle
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let show = button("Show in Finder", symbol: "folder", tint: QMPalette.appNS, target: self, action: #selector(savedShow))
        let send = quietButton("Send to iPhone", symbol: "iphone", action: #selector(savedSend))
        let copy = quietButton("Copy", symbol: "doc.on.doc", action: #selector(savedCopy))
        let close = quietButton("Close", symbol: "xmark", action: #selector(savedClose))
        show.setAccessibilityIdentifier("rec-show")
        send.setAccessibilityIdentifier("rec-send")
        copy.setAccessibilityIdentifier("rec-copy")
        close.setAccessibilityIdentifier("rec-close")
        [show, send, copy, close].forEach { $0.controlSize = .small }
        let buttons = NSStackView(views: [show, send, copy, close])
        buttons.orientation = .horizontal
        buttons.spacing = 6
        let status = label("", size: 12)
        status.isHidden = true
        status.setAccessibilityIdentifier("rec-status")
        savedStatus = status
        let col = NSStackView(views: [titleRow, name, buttons, status])
        col.orientation = .vertical
        col.alignment = .leading
        col.spacing = 6
        col.edgeInsets = NSEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
        let size = NSSize(width: 440, height: 108)
        let panel = makeFloatingPanel(col, size: size, keyable: true)
        (panel as? KeyableFloatingPanel)?.onEscape = { [weak self] in self?.closeSavedPanel() }
        panel.setFrameOrigin(panelOrigin(size: size, near: recRect))
        panel.makeKeyAndOrderFront(nil)
        savedPanel = panel
    }

    private func quietButton(_ title: String, symbol: String, action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        b.imagePosition = .imageLeading
        b.bezelStyle = .rounded
        return b
    }

    private func say(_ text: String, ok: Bool?) {
        savedStatus?.stringValue = text
        savedStatus?.textColor = ok == nil ? .secondaryLabelColor : (ok! ? .systemGreen : .systemRed)
        savedStatus?.isHidden = false
    }

    @objc private func savedShow() { if let url = recURL { NSWorkspace.shared.activateFileViewerSelecting([url]) } }
    @objc private func savedCopy() {
        guard let url = recURL else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([url as NSURL])
    }
    @objc private func savedSend() {
        guard let url = recURL, FileManager.default.fileExists(atPath: url.path) else { say("Could not send", ok: false); return }
        say("Sending to iPhone…", ok: nil)
        QuickMarkController.sendHookDone(url) { [weak self] ok in   // the same send the marking window uses
            let waits = ok && ConnectionWatch.shared.pause != nil
            self?.say(waits ? "Waiting to go to iPhone" : ok ? "Sent to iPhone" : "Could not send", ok: waits ? nil : ok)
        }
    }
    @objc private func savedClose() { closeSavedPanel() }

    private func cleanupRecording() {
        recPanel?.orderOut(nil)
        recPanel = nil
        recTimer?.invalidate()
        recTimer = nil
        recStream = nil
        recOutput = nil
        isRecording = false
    }

    // SCRecordingOutputDelegate
    func recordingOutputDidFinishRecording(_ recordingOutput: SCRecordingOutput) {
        DispatchQueue.main.async { self.revealRecording() }
    }
    func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: Error) {
        NSLog("Quick Mark: recording output error: \(error)")
    }
    // SCStreamDelegate
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        NSLog("Quick Mark: stream stopped: \(error)")
        DispatchQueue.main.async { self.revealRecording(); self.cleanupRecording() }
    }
}

// MARK: - Stitching

/// Puts frames of a scrolling area under each other by finding how far the picture moved.
final class Stitcher {
    private let maxRows: Int
    private var width = 0, height = 0
    private var pixels = [UInt8]()          // all rows so far, RGBA
    private var lastHashes = [UInt64]()
    private(set) var rows = 0
    var full: Bool { rows >= maxRows }

    init(maxRows: Int) { self.maxRows = maxRows }

    private func bytes(_ img: CGImage) -> [UInt8]? {
        let w = img.width, h = img.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ok = data.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return ok ? data : nil
    }

    private func hashes(_ d: [UInt8], w: Int, h: Int) -> [UInt64] {
        var out = [UInt64](repeating: 0, count: h)
        d.withUnsafeBufferPointer { p in
            for y in 0..<h {
                var hv: UInt64 = 1469598103934665603
                var i = y * w * 4
                let end = i + w * 4
                while i < end {
                    hv = (hv ^ UInt64(p[i] & 0xFC)) &* 1099511628211
                    hv = (hv ^ UInt64(p[i + 1] & 0xFC)) &* 1099511628211
                    hv = (hv ^ UInt64(p[i + 2] & 0xFC)) &* 1099511628211
                    i += 8   // every second pixel
                }
                out[y] = hv
            }
        }
        return out
    }

    @discardableResult
    func add(_ img: CGImage) -> Bool {
        if rows == 0 {
            guard let d = bytes(img) else { return false }
            width = img.width; height = img.height
            pixels = d
            rows = height
            lastHashes = hashes(d, w: width, h: height)
            return true
        }
        guard img.width == width, img.height == height, let d = bytes(img) else { return false }
        let new = hashes(d, w: width, h: height)
        let h = height
        // No movement?
        var diff = 0
        for i in 0..<h where lastHashes[i] != new[i] { diff += 1 }
        if diff <= h / 100 { return false }
        // Content moved up by `shift` rows: last[shift + i] == new[i].
        let minOverlap = max(16, h / 8)
        var found = 0
        if h > minOverlap {
            for shift in 1..<(h - minOverlap) {
                let overlap = h - shift
                let allowed = overlap / 50
                var bad = 0
                var i = 0
                while i < overlap {
                    if lastHashes[shift + i] != new[i] { bad += 1; if bad > allowed { break } }
                    i += 1
                }
                if bad <= allowed { found = shift; break }
            }
        }
        guard found > 0 else { return false }   // moved too far or not at all in this frame; wait for the next one
        let take = min(found, maxRows - rows)
        pixels.append(contentsOf: d[((h - found) * width * 4)..<((h - found + take) * width * 4)])
        rows += take
        lastHashes = new
        return true
    }

    func image() -> CGImage? {
        guard rows > 0, width > 0 else { return nil }
        let data = Data(pixels)
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(width: width, height: rows, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

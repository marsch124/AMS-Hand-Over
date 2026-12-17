import AppKit
import SwiftUI
import QuickMarkCore

// History (reopen with marks still editable), style sets, beautify and quick send.

// MARK: Marks as data

/// A mark written as plain data, so a picture can be reopened later with its marks still editable.
struct MarkRecord: Codable {
    var kind: String
    var points: [Double]          // x, y pairs, or a rect as x, y, w, h
    var text: String?
    var flags: [String: Bool]?
    var number: Double?           // bend, text size, counter radius
    var cap: String?
    var rgba: [Double]
    var width: Double
    var angle: Double
    var corner: Double?           // 0.26: rounded-box radius
    var fill: Double?             // 0.27: fill strength 0…1
    var info: Bool?               // 0.30: an Info box
    var tip: [Double]?            // 0.30: where its line points (x, y)
    var extra: [String: String]?  // 0.43: outline, marker, focus (spotlight/magnifier), hide (mosaic/blur/solid)

    init(_ m: Mark) {
        let c = m.colour.usingColorSpace(.sRGB) ?? m.colour
        rgba = [Double(c.redComponent), Double(c.greenComponent), Double(c.blueComponent), Double(c.alphaComponent)]
        width = Double(m.width); angle = Double(m.angle); corner = Double(m.corner); fill = Double(m.fill)
        if m.info { info = true; tip = m.tip.map { [Double($0.x), Double($0.y)] } }
        func pts(_ p: [CGPoint]) -> [Double] { p.flatMap { [Double($0.x), Double($0.y)] } }
        var e: [String: String] = [:]
        if m.outline { e["outline"] = "1" }; if m.marker { e["marker"] = "1" }
        if let f = m.focus { e["focus"] = f.rawValue }; if m.hideStyle != .mosaic { e["hide"] = m.hideStyle.rawValue }
        if m.focus == .magnifier, let t = m.tip { e["spot"] = LensRule.spotText(x: Double(t.x), y: Double(t.y)) }   // 0.44
        extra = e.isEmpty ? nil : e
        switch m.kind {
        case .arrow(let a, let b, let k): kind = "arrow"; points = pts([a, b]); number = Double(k)
        case .rect(let r, let f, let ro): kind = "rect"; points = [r.minX, r.minY, r.width, r.height].map(Double.init); flags = ["filled": f, "rounded": ro]
        case .line(let a, let b, let d, let cp): kind = "line"; points = pts([a, b]); flags = ["dashed": d]; cap = cp.rawValue
        case .pen(let p): kind = "pen"; points = pts(p)
        case .text(let o, let s, let size, let bold, let box): kind = "text"; points = pts([o]); text = s; number = Double(size); flags = ["bold": bold, "box": box]
        case .counter(let c, let label, let r): kind = "counter"; points = pts([c]); text = label; number = Double(r)
        case .hide(let r): kind = "hide"; points = [r.minX, r.minY, r.width, r.height].map(Double.init)
        }
    }

    var mark: Mark? {
        var p: [CGPoint] = []
        var i = 0
        while i + 1 < points.count { p.append(CGPoint(x: points[i], y: points[i + 1])); i += 2 }
        let k: Mark.Kind
        switch kind {
        case "arrow" where p.count == 2: k = .arrow(p[0], p[1], bend: CGFloat(number ?? 0))
        case "rect" where points.count == 4:
            k = .rect(CGRect(x: points[0], y: points[1], width: points[2], height: points[3]), filled: flags?["filled"] ?? false, rounded: flags?["rounded"] ?? false)
        case "line" where p.count == 2: k = .line(p[0], p[1], dashed: flags?["dashed"] ?? false, cap: LineCap(rawValue: cap ?? "") ?? .none)
        case "pen" where !p.isEmpty: k = .pen(p)
        case "text" where p.count == 1: k = .text(origin: p[0], text ?? "", size: CGFloat(number ?? 18), bold: flags?["bold"] ?? true, box: flags?["box"] ?? false)
        case "hide" where points.count == 4: k = .hide(CGRect(x: points[0], y: points[1], width: points[2], height: points[3]))
        case "counter" where p.count == 1: k = .counter(centre: p[0], label: text ?? "1", radius: CGFloat(number ?? 9))
        default: return nil
        }
        let colour = NSColor(srgbRed: rgba[safe: 0] ?? 1, green: rgba[safe: 1] ?? 0, blue: rgba[safe: 2] ?? 0, alpha: rgba[safe: 3] ?? 1)
        var m = Mark(kind: k, colour: colour, width: CGFloat(width), angle: CGFloat(angle))
        if let c = corner { m.corner = CGFloat(c) }
        if let f = fill { m.fill = CGFloat(f) }
        if let e = extra {
            m.outline = e["outline"] == "1"; m.marker = e["marker"] == "1"
            m.focus = e["focus"].flatMap(FocusKind.init(rawValue:)); m.hideStyle = e["hide"].flatMap(HideStyle.init(rawValue:)) ?? .mosaic
            if m.focus == .magnifier, let s = e["spot"].flatMap(LensRule.spot(from:)) { m.tip = CGPoint(x: s.x, y: s.y) }   // 0.44
        }
        if info == true { m.info = true; if let t = tip, t.count == 2 { m.tip = CGPoint(x: t[0], y: t[1]) } }
        return m
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

// MARK: History

/// The last 20 marked pictures: the picture without marks, the marks as data, and a small finished copy for the menu.
enum History {
    struct Saved: Codable {
        var width: Double, height: Double
        var crop: [Double]?
        var marks: [MarkRecord]
        var date: Date
    }
    struct Item { let folder: URL; let date: Date; var thumb: URL { folder.appendingPathComponent("finished.png") } }

    static let keep = ShotHistory.keep   // 0.24: 40 (was 20), and every capture, not only marked ones
    static var root: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AMS Hand Over/History", isDirectory: true)
    }

    static func list() -> [Item] {
        let dirs = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return dirs.compactMap { d -> Item? in
            guard let data = try? Data(contentsOf: d.appendingPathComponent("marks.json")),
                  let s = try? JSONDecoder().decode(Saved.self, from: data) else { return nil }
            return Item(folder: d, date: s.date)
        }.sorted { $0.date > $1.date }
    }

    /// One folder per editing session; saving again replaces it. Only the newest 20 stay.
    static func store(session: UUID, started: Date, base: CGImage, pointSize: CGSize, marks: [Mark], crop: CGRect?, finished: Data?) {
        let d = root.appendingPathComponent(session.uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        let basePath = d.appendingPathComponent("base.png")
        let hides = marks.filter { if case .hide = $0.kind { return true } else { return false } }
        if !hides.isEmpty {
            // A Hide mark: only the picture with the hidden areas already turned into the mosaic is kept, never the readable original.
            let masked = MarkDrawing.flatten(base: base, pointSize: pointSize, marks: hides) ?? base
            if let png = MarkDrawing.pngData(masked) { try? png.write(to: basePath) }
        } else if !FileManager.default.fileExists(atPath: basePath.path), let png = MarkDrawing.pngData(base) { try? png.write(to: basePath) }
        if let finished { try? finished.write(to: d.appendingPathComponent("finished.png")) }
        let s = Saved(width: Double(pointSize.width), height: Double(pointSize.height),
                      crop: crop.map { [$0.minX, $0.minY, $0.width, $0.height].map(Double.init) },
                      marks: marks.map(MarkRecord.init), date: Date())
        if let data = try? JSONEncoder().encode(s) { try? data.write(to: d.appendingPathComponent("marks.json")) }
        for old in list().dropFirst(keep) { try? FileManager.default.removeItem(at: old.folder) }
        ShotFolder.put(session: session.uuidString, started: started, png: finished ?? (marks.isEmpty ? (try? Data(contentsOf: basePath)) : nil))   // never the unmarked original under marks
        ShotFolder.sync(live: Set(list().map { $0.folder.lastPathComponent }))
    }

    static func load(_ item: Item) -> (image: CGImage, size: CGSize, marks: [Mark], crop: CGRect?)? {
        guard let data = try? Data(contentsOf: item.folder.appendingPathComponent("marks.json")),
              let s = try? JSONDecoder().decode(Saved.self, from: data),
              let src = CGImageSourceCreateWithURL(item.folder.appendingPathComponent("base.png") as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        let crop = s.crop.flatMap { $0.count == 4 ? CGRect(x: $0[0], y: $0[1], width: $0[2], height: $0[3]) : nil }
        return (img, CGSize(width: s.width, height: s.height), s.marks.compactMap(\.mark), crop)
    }
}

// MARK: Pictures › Hand Over history (0.24)

/// Plain PNG copies of the newest captures, where AMS Launch Mate finds them ("hist" in its bar).
/// A hidden index ties each file to its editing session, so a history link reopens it with its marks.
enum ShotFolder {
    static var folder: URL {
        // Real home (not the sandbox container), so the Pictures permission applies.
        URL(fileURLWithPath: String(cString: getpwuid(getuid()).pointee.pw_dir)).appendingPathComponent("Pictures/Hand Over history", isDirectory: true)
    }
    private static var indexURL: URL { folder.appendingPathComponent(ShotHistory.indexName) }

    static func index() -> [String: String] {
        guard let d = try? Data(contentsOf: indexURL) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: d)) ?? [:]
    }
    private static func write(_ index: [String: String]) {
        if let d = try? JSONEncoder().encode(index) { try? d.write(to: indexURL, options: .atomic) }
    }

    /// The finished picture of one session; saving again replaces the same file.
    static func put(session: String, started: Date, png: Data?) {
        guard let png else { return }
        do { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        catch { NSLog("Hand Over: no history folder in Pictures: \(error)"); return }
        var idx = index()
        let name = idx.first { $0.value == session }?.key
            ?? ShotHistory.freeName(ShotHistory.fileName(for: started), session: session, index: idx)
        do { try png.write(to: folder.appendingPathComponent(name), options: .atomic) }
        catch { NSLog("Hand Over: could not keep the picture in Pictures › Hand Over history: \(error)"); return }
        idx[name] = session
        write(idx)
    }

    /// Files whose session left the app's History go too.
    static func sync(live: Set<String>) {
        let p = ShotHistory.prune(index: index(), liveSessions: live)
        for f in p.remove { try? FileManager.default.removeItem(at: folder.appendingPathComponent(f)) }
        if !p.remove.isEmpty { write(p.index) }
    }

    /// The editing session of a file in the folder, if it is still in History.
    static func session(of file: String) -> History.Item? {
        guard let s = index()[file] else { return nil }
        let d = History.root.appendingPathComponent(s, isDirectory: true)
        guard FileManager.default.fileExists(atPath: d.appendingPathComponent("marks.json").path) else { return nil }
        return History.Item(folder: d, date: Date())
    }
}

// MARK: Style sets

/// Saved colours and choices for a kind of job, e.g. "Bug report".
struct StyleSet: Codable, Identifiable {
    var id: String { name }
    var name: String
    var colours: [String: String]
    var thickness: String
    var rectFilled: Bool, rectRounded: Bool, lineDashed: Bool
    var lineCap: String
    var textBox: Bool, textBold: Bool
    var textSize: String

    static let key = "styleSets"
    static func all() -> [StyleSet] {
        guard let d = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([StyleSet].self, from: d)) ?? []
    }
    static func saveAll(_ sets: [StyleSet]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(sets), forKey: key)
    }
    static func put(_ s: StyleSet) {
        var sets = all().filter { $0.name != s.name }
        sets.append(s); sets.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        saveAll(sets)
    }
    static func remove(_ name: String) { saveAll(all().filter { $0.name != name }) }
}

extension EditorState {
    func currentStyle(named name: String) -> StyleSet {
        StyleSet(name: name, colours: Dictionary(uniqueKeysWithValues: colours.map { ($0.key.rawValue, $0.value.rawValue) }),
                 thickness: thickness.rawValue, rectFilled: rectFilled, rectRounded: rectRounded, lineDashed: lineDashed,
                 lineCap: lineCap.rawValue, textBox: textBox, textBold: textBold, textSize: textSize.rawValue)
    }
    func apply(_ s: StyleSet) {
        for (t, c) in s.colours {
            if let tool = Tool(rawValue: t), let colour = MarkColour(rawValue: c) { colours[tool] = colour; AppSettings.setColour(colour, for: tool) }
        }
        thickness = Thickness(rawValue: s.thickness) ?? thickness
        rectFilled = s.rectFilled; rectRounded = s.rectRounded; lineDashed = s.lineDashed
        lineCap = LineCap(rawValue: s.lineCap) ?? lineCap
        textBox = s.textBox; textBold = s.textBold
        textSize = TextSize(rawValue: s.textSize) ?? textSize
        styleName = s.name
    }
}

// MARK: Beautify

enum BeautyBackground: String, CaseIterable, Identifiable {
    case grey, white, blue, violet, sand
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var ns: NSColor {
        switch self {
        case .grey: return NSColor(srgbRed: 0.90, green: 0.91, blue: 0.93, alpha: 1)
        case .white: return .white
        case .blue: return NSColor(srgbRed: 0.80, green: 0.87, blue: 0.98, alpha: 1)
        case .violet: return NSColor(srgbRed: 0.88, green: 0.84, blue: 0.98, alpha: 1)
        case .sand: return NSColor(srgbRed: 0.97, green: 0.92, blue: 0.84, alpha: 1)
        }
    }
    static let key = "beautyBackground"
    static var chosen: BeautyBackground { BeautyBackground(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .grey }
}

extension MarkDrawing {
    /// The picture on a calm background, with rounded corners and a soft shadow.
    static func beautify(_ img: CGImage, background: NSColor) -> CGImage? {
        let w = CGFloat(img.width), h = CGFloat(img.height)
        let pad = min(160, max(40, max(w, h) * 0.06)).rounded()
        let radius = max(8, min(w, h) * 0.02)
        let W = Int(w + pad * 2), H = Int(h + pad * 2)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        ctx.setFillColor(background.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
        let r = CGRect(x: pad, y: pad, width: w, height: h)
        let path = CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -pad * 0.12), blur: pad * 0.45, color: NSColor.black.withAlphaComponent(0.28).cgColor)
        ctx.addPath(path); ctx.setFillColor(NSColor.white.cgColor); ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(path); ctx.clip()
        ctx.draw(img, in: r)
        ctx.restoreGState()
        return ctx.makeImage()
    }
}

// MARK: Quick send

/// One person the marked picture goes to in Messages (Messages opens with the picture; you press Send there).
enum QuickSend {
    static let nameKey = "quickSendName"
    static let addressKey = "quickSendAddress"
    static var name: String { UserDefaults.standard.string(forKey: nameKey).flatMap { $0.isEmpty ? nil : $0 } ?? "Anna" }
    static var address: String { UserDefaults.standard.string(forKey: addressKey) ?? "" }

    static func send(_ url: URL) -> Bool {
        guard !address.isEmpty, let service = NSSharingService(named: .composeMessage) else { return false }
        service.recipients = [address]
        guard service.canPerform(withItems: [url]) else { return false }
        service.perform(withItems: [url])
        return true
    }
}

// MARK: Straight help

enum Snap {
    /// `b` turned round `a` to the nearest 5 degrees, same length (Shift while drawing).
    static func toStep(from a: CGPoint, to b: CGPoint) -> CGPoint {
        let q = Geometry.snapped(from: MarkPoint(Double(a.x), Double(a.y)), to: MarkPoint(Double(b.x), Double(b.y)))
        return CGPoint(x: q.x, y: q.y)
    }
}

// MARK: Pin (the finished picture floating above all windows)

/// A small borderless window with the finished picture; it floats above all windows on every desktop.
/// Drag anywhere to move it, drag the lower-right corner to resize it (the shape stays), right-click for Copy / Close / Close all pins.
final class PinWindow: NSPanel {
    private static var open: [PinWindow] = []
    private let png: Data

    override var canBecomeKey: Bool { false }

    static func open(_ image: CGImage, pointSize: CGSize, on screen: NSScreen) {
        guard let data = MarkDrawing.pngData(image) else { return }
        let fit = PinRule.size(picture: (Double(pointSize.width), Double(pointSize.height)), screen: (Double(screen.frame.width), Double(screen.frame.height)))
        let size = NSSize(width: fit.w, height: fit.h)
        // Bottom right of the screen, each new pin a little up and left of the last one.
        let vis = screen.visibleFrame, n = CGFloat(open.count % 8)
        let origin = NSPoint(x: max(vis.minX, vis.maxX - size.width - 24 - n * 28), y: max(vis.minY, vis.minY + 24 + n * 28))
        let w = PinWindow(contentRect: NSRect(origin: origin, size: size), png: data, image: NSImage(cgImage: image, size: pointSize))
        open.append(w)
        w.orderFrontRegardless()
    }

    static func closeAll() { for w in open { w.orderOut(nil) }; open.removeAll() }
    fileprivate func closePin() { orderOut(nil); PinWindow.open.removeAll { $0 === self } }
    fileprivate func copyPicture() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setData(png, forType: .png)
    }

    private init(contentRect: NSRect, png: Data, image: NSImage) {
        self.png = png
        super.init(contentRect: contentRect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        contentView = PinView(frame: NSRect(origin: .zero, size: contentRect.size), image: image)
        setAccessibilityIdentifier("pin-window")
    }
}

private final class PinView: NSView {
    private let image: NSImage
    private let aspect: Double
    private var hovering = false { didSet { closeButton.isHidden = !hovering; needsDisplay = true } }
    private var resizing = false
    private let closeButton = NSButton()
    private var pin: PinWindow? { window as? PinWindow }

    init(frame: NSRect, image: NSImage) {
        self.image = image
        aspect = Double(image.size.width / max(1, image.size.height))
        super.init(frame: frame)
        // A small close button (a cross and the word "Close"), shown while the pointer rests on the picture.
        closeButton.isBordered = false
        closeButton.wantsLayer = true
        closeButton.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.62).cgColor
        closeButton.layer?.cornerRadius = 8
        closeButton.attributedTitle = NSAttributedString(string: "Close", attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: NSColor.white])
        closeButton.image = NSImage(systemSymbolName: "xmark", accessibilityDescription: "Close")?.withSymbolConfiguration(.init(pointSize: 9, weight: .bold))
        closeButton.contentTintColor = .white
        closeButton.imagePosition = .imageLeading
        closeButton.target = self
        closeButton.action = #selector(closeTapped)
        closeButton.isHidden = true
        closeButton.setAccessibilityIdentifier("pin-close")
        closeButton.setAccessibilityLabel("Close")
        closeButton.frame = NSRect(x: frame.width - 66, y: frame.height - 24, width: 60, height: 18)
        closeButton.autoresizingMask = [.minXMargin, .minYMargin]
        addSubview(closeButton)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways, .mouseEnteredAndExited, .inVisibleRect], owner: self, userInfo: nil))
    }
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        image.draw(in: bounds, from: .zero, operation: .copy, fraction: 1)
        if hovering {   // the corner you drag to resize
            NSColor.black.withAlphaComponent(0.55).setStroke()
            for d in [6.0, 10.0, 14.0] {
                let p = NSBezierPath(); p.lineWidth = 1.5
                p.move(to: NSPoint(x: bounds.maxX - d, y: 3)); p.line(to: NSPoint(x: bounds.maxX - 3, y: d)); p.stroke()
            }
        }
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }
    @objc private func closeTapped() { pin?.closePin() }

    private func inCorner(_ p: NSPoint) -> Bool { p.x > bounds.maxX - 20 && p.y < 20 }

    override func resetCursorRects() {
        addCursorRect(NSRect(x: bounds.maxX - 20, y: 0, width: 20, height: 20), cursor: .crosshair)
        addCursorRect(bounds.insetBy(dx: 0, dy: 0), cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        guard let w = window else { return }
        if inCorner(convert(event.locationInWindow, from: nil)) { resizing = true; return }
        w.performDrag(with: event)
    }

    override func mouseDragged(with event: NSEvent) {
        guard resizing, let w = window else { return }
        let p = convert(event.locationInWindow, from: nil)
        let s = PinRule.resized(width: Double(p.x), aspect: aspect)
        // The top left corner stays where it is.
        let top = w.frame.maxY
        w.setFrame(NSRect(x: w.frame.minX, y: top - s.h, width: s.w, height: s.h), display: true)
    }

    override func mouseUp(with event: NSEvent) { resizing = false }

    override func menu(for event: NSEvent) -> NSMenu? {
        let m = NSMenu()
        let copy = NSMenuItem(title: "Copy", action: #selector(copyTapped), keyEquivalent: ""); copy.target = self
        let close = NSMenuItem(title: "Close", action: #selector(closeTapped), keyEquivalent: ""); close.target = self
        let all = NSMenuItem(title: "Close all pins", action: #selector(closeAllTapped), keyEquivalent: ""); all.target = self
        m.addItem(copy); m.addItem(close); m.addItem(all)
        return m
    }
    @objc private func copyTapped() { pin?.copyPicture() }
    @objc private func closeAllTapped() { PinWindow.closeAll() }
}

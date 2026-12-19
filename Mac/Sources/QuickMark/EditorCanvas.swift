import SwiftUI
import AppKit
import Combine
import QuickMarkCore

/// A text box typed in place. Enter = new line, ⌘Return commits, Escape drops it.
final class MarkTextView: NSTextView {
    var onCommit: () -> Void = {}
    var onDrop: () -> Void = {}
    /// 0.43: the turn while typing (radians). AppKit can reset a layer's turn when it lays the view out, so it is put back each time.
    var turn: CGFloat = 0 { didSet { applyTurn() } }
    func applyTurn() {
        guard let layer else { return }
        let w = bounds.width, h = bounds.height
        let ax = layer.anchorPoint.x * w, ay = layer.anchorPoint.y * h
        let t = CGAffineTransform(translationX: w / 2 - ax, y: h / 2 - ay).rotated(by: turn).translatedBy(x: -(w / 2 - ax), y: -(h / 2 - ay))
        if layer.affineTransform() != t { layer.setAffineTransform(t) }
    }
    override func setFrameSize(_ newSize: NSSize) { super.setFrameSize(newSize); applyTurn() }
    override func layout() { super.layout(); applyTurn() }
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); DispatchQueue.main.async { [weak self] in self?.applyTurn() } }
    override func draw(_ dirtyRect: NSRect) { applyTurn(); super.draw(dirtyRect) }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53, !hasMarkedText() { onCommit(); return }   // 0.45: Esc = done, the words stay
        if (event.keyCode == 36 || event.keyCode == 76), event.modifierFlags.contains(.command) { onCommit(); return }
        super.keyDown(with: event)
    }
}

enum HandleKind: Equatable {
    case end(Int)
    case box(CropHandle)
    case rotate
    case scale
    case bend
}

private enum Drag {
    case move(start: CGPoint, original: Mark)
    case handle(HandleKind, original: Mark, anchorStart: CGPoint)
    case cropHandle(CropHandle)
    case cropNew
    case draw
    case pan(from: CGPoint, pan: CGPoint)
    case zoomFrame
    /// 0.30: an Info box: press at the thing, let go where the box should sit.
    case infoNew
}

final class EditorCanvas: NSView, NSTextViewDelegate {
    let base: CGImage
    let state: EditorState
    private var draft: Mark?
    private var cropDraft: CGRect?
    private var zoomDraft: CGRect?
    /// The view: 1 = the whole picture; more = zoomed in, with `pan` the shift in view points.
    private(set) var zoom: CGFloat = 1 { didSet { if state.zoomShown != zoom { state.zoomShown = zoom } } }
    private(set) var pan: CGPoint = .zero
    private var spaceDown = false
    /// Set by the editor: the picture window was moved by Space + drag (the bar follows unless he placed it himself).
    var onWindowMoved: (() -> Void)?
    private var drag: Drag?
    private var didCheckpoint = false
    private var start: CGPoint = .zero
    private var textView: MarkTextView?
    /// The text mark whose words are being changed in place (it is not drawn meanwhile).
    private var editingID: UUID?
    private var tick: String?
    private var sink: AnyCancellable?

    init(base: CGImage, size: CGSize, state: EditorState) {
        self.base = base
        self.state = state
        super.init(frame: NSRect(origin: .zero, size: size))
        sink = state.objectWillChange.sink { [weak self] _ in DispatchQueue.main.async { self?.needsDisplay = true; self?.window?.invalidateCursorRects(for: self!) } }
        // 0.43: a word picked from Recent goes into the open text box.
        state.onInsertWords = { [weak self] w in
            guard let self, let tv = self.textView else { return false }
            tv.insertText(w, replacementRange: tv.selectedRange())
            self.window?.makeFirstResponder(tv)
            return true
        }
        state.onTextAngle = { [weak self] in self?.followTextAngle() }
    }
    private func followTextAngle() {
        guard textView != nil, pendingText?.info == false else { return }
        // 0.44: while changing the words of a text already there, its own turn (Turn now changes it live); a new text: the Turn choice.
        if let id = editingID { typingAngle = state.marks.first { $0.id == id }?.angle ?? typingAngle }
        else { typingAngle = CGFloat(state.textAngle * .pi / 180) }
        turnTypingBox(); needsDisplay = true
    }
    /// 0.43: thin lines showing what a moved mark lines up with (picture points), and the box's turn while typing.
    private var guideX: CGFloat?
    private var guideY: CGFloat?
    private var typingAngle: CGFloat = 0
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    var isEditingText: Bool { textView != nil }
    var pointSize: CGSize { bounds.size }
    private var cropFrame: CGRect { state.crop ?? bounds }

    override func resetCursorRects() {
        switch state.tool {
        case .text: addCursorRect(bounds, cursor: .iBeam)
        case .info: addCursorRect(bounds, cursor: .crosshair)
        case .select: addCursorRect(bounds, cursor: .arrow)
        case .pan: addCursorRect(bounds, cursor: .openHand)
        case .zoom: addCursorRect(bounds, cursor: .crosshair)
        default: addCursorRect(bounds, cursor: .crosshair)
        }
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        let move = NSAffineTransform(); move.translateX(by: pan.x, yBy: pan.y); move.scale(by: zoom); move.concat()
        NSImage(cgImage: base, size: bounds.size).draw(in: bounds, from: .zero, operation: .copy, fraction: 1,
                                                       respectFlipped: true, hints: nil)
        MarkDrawing.draw(state.marks.filter { $0.id != editingID } + (draft.map { [$0] } ?? []), base: base, pointSize: bounds.size)
        if let i = infoLine {
            NSColor.systemBlue.withAlphaComponent(0.8).setStroke()
            let l = NSBezierPath(); l.lineWidth = 1.5 / zoom; l.setLineDash([4 / zoom, 3 / zoom], count: 2, phase: 0)
            l.move(to: i.from); l.line(to: i.to); l.stroke()
        }
        if let tv = textView, let pt = pendingText, pt.info {
            let sz = Mark.textSizeNeeded(tv.string.isEmpty ? "Info" : tv.string, size: pt.size, bold: pt.bold, box: true)
            MarkDrawing.drawInfoBox(CGRect(origin: tv.frame.origin, size: sz), tip: pt.tip, colour: pt.colour)
        }
        if let tv = textView {
            NSColor.systemBlue.withAlphaComponent(0.8).setStroke()
            let p = NSBezierPath(rect: tv.frame.insetBy(dx: -3, dy: -2))
            if typingAngle != 0 {
                let c = CGPoint(x: tv.frame.midX, y: tv.frame.midY), t = NSAffineTransform()
                t.translateX(by: c.x, yBy: c.y); t.rotate(byRadians: typingAngle); t.translateX(by: -c.x, yBy: -c.y)
                p.transform(using: t as AffineTransform)
            }
            p.lineWidth = 1
            p.setLineDash([3, 2], count: 2, phase: 0)
            p.stroke()
        }
        if guideX != nil || guideY != nil {
            NSColor.systemBlue.withAlphaComponent(0.9).setStroke()
            let g = NSBezierPath(); g.lineWidth = 1 / zoom
            if let x = guideX { g.move(to: CGPoint(x: x, y: 0)); g.line(to: CGPoint(x: x, y: bounds.height)) }
            if let y = guideY { g.move(to: CGPoint(x: 0, y: y)); g.line(to: CGPoint(x: bounds.width, y: y)) }
            g.stroke()
        }
        drawCrop()
        if let m = state.selectedMark, state.tool == .select, m.id != editingID { drawSelection(m) }
        if let z = zoomDraft {
            NSColor.systemBlue.setStroke()
            let zp = NSBezierPath(rect: z); zp.lineWidth = 1 / zoom; zp.setLineDash([4 / zoom, 3 / zoom], count: 2, phase: 0); zp.stroke()
        }
        NSGraphicsContext.restoreGraphicsState()
        if zoom > 1.001 { drawZoomBadge() }
        // A thin blue edge shows where the area ends (not part of the picture).
        NSColor.systemBlue.setStroke()
        let edge = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5))
        edge.lineWidth = 1
        edge.stroke()
        if let t = tick { drawTick(t) }
    }

    private func drawZoomBadge() {
        let text = "\(Int((zoom * 100).rounded()))%  \u{00B7}  \u{2318}0 shows all" as NSString
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: NSColor.white]
        let size = text.size(withAttributes: attrs)
        let r = CGRect(x: 8, y: bounds.height - size.height - 14, width: size.width + 12, height: size.height + 4)
        NSColor.black.withAlphaComponent(0.65).setFill()
        NSBezierPath(roundedRect: r, xRadius: 5, yRadius: 5).fill()
        text.draw(at: CGPoint(x: r.minX + 6, y: r.minY + 2), withAttributes: attrs)
    }

    private func drawCrop() {
        let live = cropDraft ?? state.crop
        guard live != nil || state.tool == .crop else { return }
        let c = live ?? bounds
        if live != nil {
            let dim = NSBezierPath(rect: bounds)
            dim.append(NSBezierPath(rect: c)); dim.windingRule = .evenOdd
            NSColor.black.withAlphaComponent(0.55).setFill()
            dim.fill()
        }
        let showFrame = state.tool == .crop || (state.tool == .select && state.crop != nil && state.selection == nil)
        guard showFrame else { return }
        NSColor.white.setStroke()
        let p = NSBezierPath(rect: c.insetBy(dx: 0.5, dy: 0.5))
        p.lineWidth = 1; p.stroke()
        for h in CropHandle.allCases { drawSquare(at: handlePoint(h, in: c), colour: QMPalette.cropNS) }
    }

    private func drawSquare(at p: CGPoint, colour: NSColor) {
        let h = 4 / zoom
        let r = CGRect(x: p.x - h, y: p.y - h, width: h * 2, height: h * 2)
        NSColor.white.setFill(); NSBezierPath(rect: r).fill()
        colour.setStroke(); let b = NSBezierPath(rect: r); b.lineWidth = 1.5 / zoom; b.stroke()
    }

    private func drawCircle(at p: CGPoint, colour: NSColor) {
        let h = 5 / zoom
        let r = CGRect(x: p.x - h, y: p.y - h, width: h * 2, height: h * 2)
        NSColor.white.setFill(); NSBezierPath(ovalIn: r).fill()
        colour.setStroke(); let b = NSBezierPath(ovalIn: r); b.lineWidth = 1.5 / zoom; b.stroke()
    }

    private func drawSelection(_ m: Mark) {
        let blue = NSColor.systemBlue
        // Dashed frame round the mark (turned with it).
        NSGraphicsContext.saveGraphicsState()
        if m.angle != 0 {
            let c = m.centre
            let t = NSAffineTransform()
            t.translateX(by: c.x, yBy: c.y); t.rotate(byRadians: m.angle); t.translateX(by: -c.x, yBy: -c.y)
            t.concat()
        }
        blue.setStroke()
        let f = NSBezierPath(rect: m.frame.insetBy(dx: -4, dy: -4))
        f.lineWidth = 1; f.setLineDash([4, 3], count: 2, phase: 0); f.stroke()
        NSGraphicsContext.restoreGraphicsState()
        for (kind, p) in handles(of: m) {
            switch kind {
            case .box: drawSquare(at: p, colour: blue)
            default: drawCircle(at: p, colour: kind == .rotate ? NSColor.systemGreen : kind == .bend ? NSColor.systemOrange : blue)
            }
        }
    }

    private func drawTick(_ text: String) {
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13, weight: .semibold), .foregroundColor: NSColor.white]
        let size = (text as NSString).size(withAttributes: attrs)
        let w = size.width + 38, h = size.height + 10
        let r = NSRect(x: bounds.midX - w / 2, y: 10, width: w, height: h)
        QMPalette.appNS.setFill()
        NSBezierPath(roundedRect: r, xRadius: h / 2, yRadius: h / 2).fill()
        if let img = NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 12, weight: .bold)) {
            let tinted = img.copy() as! NSImage
            tinted.lockFocus(); NSColor.white.set(); NSRect(origin: .zero, size: tinted.size).fill(using: .sourceAtop); tinted.unlockFocus()
            tinted.draw(in: NSRect(x: r.minX + 12, y: r.minY + (h - 12) / 2, width: 12, height: 12), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        (text as NSString).draw(at: NSPoint(x: r.minX + 28, y: r.minY + 5), withAttributes: attrs)
    }

    func clearTick() { tick = nil; needsDisplay = true }

    func showTick(_ text: String) {
        tick = text
        needsDisplay = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in self?.tick = nil; self?.needsDisplay = true }
    }

    // MARK: Handles

    private func handlePoint(_ h: CropHandle, in r: CGRect) -> CGPoint {
        switch h {
        case .topLeft: return CGPoint(x: r.minX, y: r.minY)
        case .top: return CGPoint(x: r.midX, y: r.minY)
        case .topRight: return CGPoint(x: r.maxX, y: r.minY)
        case .right: return CGPoint(x: r.maxX, y: r.midY)
        case .bottomRight: return CGPoint(x: r.maxX, y: r.maxY)
        case .bottom: return CGPoint(x: r.midX, y: r.maxY)
        case .bottomLeft: return CGPoint(x: r.minX, y: r.maxY)
        case .left: return CGPoint(x: r.minX, y: r.midY)
        }
    }

    private func turn(_ p: CGPoint, _ m: Mark) -> CGPoint {
        guard m.angle != 0 else { return p }
        let q = Geometry.rotate(MarkPoint(Double(p.x), Double(p.y)), around: MarkPoint(Double(m.centre.x), Double(m.centre.y)), by: Double(m.angle))
        return CGPoint(x: q.x, y: q.y)
    }

    func handles(of m: Mark) -> [(HandleKind, CGPoint)] {
        switch m.kind {
        case .arrow(let a, let b, let k): return [(.end(0), a), (.end(1), b), (.bend, Mark.curveMiddle(a, b, k))]
        case .line(let a, let b, _, _): return [(.end(0), a), (.end(1), b)]
        case .rect(let r, _, _):
            var out: [(HandleKind, CGPoint)] = CropHandle.allCases.map { (.box($0), turn(handlePoint($0, in: r), m)) }
            if m.canRotate { out.append((.rotate, turn(CGPoint(x: r.midX, y: r.minY - 24), m))) }   // 0.43: never on a spotlight or lens
            if m.focus == .magnifier, let t = m.tip { out.insert((.end(1), t), at: 0) }   // 0.44: the spot a lens beside it shows (first, so it wins over a box handle)
            return out
        case .text where m.info:
            let f = m.frame
            var out: [(HandleKind, CGPoint)] = [(.scale, CGPoint(x: f.maxX + 4, y: f.maxY + 4))]
            if let t = m.tip { out.append((.end(1), t)) }
            return out
        case .text:
            let f = m.frame
            return [(.rotate, turn(CGPoint(x: f.midX, y: f.minY - 24), m)), (.scale, turn(CGPoint(x: f.maxX + 4, y: f.maxY + 4), m))]
        case .counter(let c, _, let r): return [(.scale, CGPoint(x: c.x + r + 4, y: c.y))]
        case .pen: return []
        case .hide(let r): return CropHandle.allCases.map { (.box($0), handlePoint($0, in: r)) }
        }
    }

    private func handle(at p: CGPoint, of m: Mark) -> HandleKind? {
        handles(of: m).first { hypot($0.1.x - p.x, $0.1.y - p.y) <= 8 / zoom }?.0
    }

    private func cropHandle(at p: CGPoint) -> CropHandle? {
        let c = cropFrame
        if let h = CropHandle.allCases.first(where: { let q = handlePoint($0, in: c); return hypot(q.x - p.x, q.y - p.y) <= 8 / zoom }) { return h }
        // The picture's own edges can be dragged too.
        let t: CGFloat = 5 / zoom
        guard c.insetBy(dx: -t, dy: -t).contains(p) else { return nil }
        let l = abs(p.x - c.minX) <= t, r = abs(p.x - c.maxX) <= t, tp = abs(p.y - c.minY) <= t, bt = abs(p.y - c.maxY) <= t
        if l && tp { return .topLeft }; if r && tp { return .topRight }; if l && bt { return .bottomLeft }; if r && bt { return .bottomRight }
        if l { return .left }; if r { return .right }; if tp { return .top }; if bt { return .bottom }
        return nil
    }

    // MARK: Mouse

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        // A double-click on a text mark (Select or Text tool) changes its words in place.
        if event.clickCount == 2, state.tool == .select || state.tool == .text || state.tool == .info {
            if isEditingText, editingID == nil, (textView?.string.trimmingCharacters(in: .whitespacesAndNewlines) ?? "").isEmpty { dropText() }
            else if isEditingText { commitText() }
            let q = viewPoint(event)
            if let m = state.marks.last(where: { $0.hit(q, tolerance: 5 / zoom) }), case .text = m.kind {
                drag = nil
                beginEditing(m)
                return
            }
        }
        if isEditingText { commitText(); return }   // a click outside commits
        if state.tool == .text || state.tool == .info, zoom != 1 { resetView() }   // text is typed on the whole picture
        let p = viewPoint(event)
        start = p
        didCheckpoint = false
        let spaceHeld = spaceDown || CGEventSource.keyState(.combinedSessionState, key: 49)
        if spaceHeld || state.tool == .pan {
            // At normal size there is nothing to scroll: Space + drag (or the Pan tool) moves the whole picture window (his ask, 8 Dec 2026).
            if zoom <= 1.001, let w = window {
                NSCursor.closedHand.set()
                w.performDrag(with: event)   // returns on mouse-up
                spaceDown = CGEventSource.keyState(.combinedSessionState, key: 49)
                onWindowMoved?()
                window?.invalidateCursorRects(for: self)
                return
            }
            drag = .pan(from: convert(event.locationInWindow, from: nil), pan: pan)
            NSCursor.closedHand.set()
            return
        }
        switch state.tool {
        case .pan: break
        case .zoom: drag = .zoomFrame
        case .select:
            if let m = state.selectedMark, let h = handle(at: p, of: m) {
                drag = .handle(h, original: m, anchorStart: p); return
            }
            if var m = state.marks.last(where: { $0.hit(p, tolerance: 5 / zoom) }) {
                if event.modifierFlags.contains(.option) {   // Option-drag: move a copy, the original stays
                    state.checkpoint(); didCheckpoint = true
                    m.id = UUID()
                    state.marks.append(m)
                }
                state.selection = m.id
                drag = .move(start: p, original: m)
            } else if let h = cropHandle(at: p), state.tool == .select {
                state.selection = nil
                drag = .cropHandle(h)
            } else { state.selection = nil; drag = nil }
        case .crop:
            if state.crop != nil, let h = cropHandle(at: p) { drag = .cropHandle(h) }
            else { drag = .cropNew }
        case .text: beginText(at: p)
        case .info: drag = .infoNew; infoLine = nil
        case .counter:
            state.checkpoint()
            let radius = CGFloat(CounterSize.radius(Thickness.allCases.firstIndex(of: state.thickness) ?? 1))
            if let stamp = state.stamp.label {   // 0.43: a green tick or a red cross; the numbers do not move on
                let c = state.stamp == .tick ? MarkColour.green.ns : MarkColour.red.ns
                state.marks.append(Mark(kind: .counter(centre: p, label: stamp, radius: radius), colour: c))
            } else {
                let label = state.counter.take()
                state.marks.append(Mark(kind: .counter(centre: p, label: label, radius: radius), colour: state.colour.ns))
            }
        case .arrow, .rectangle, .line, .pen, .hide, .focus:
            drag = .draw
            draft = makeDraft(from: p, to: p)
        }
        needsDisplay = true
    }

    private func makeDraft(from a: CGPoint, to b: CGPoint) -> Mark {
        let w = CGFloat(state.thickness.points), c = state.colour.ns
        switch state.tool {
        case .arrow: return Mark(kind: .arrow(a, b, bend: 0.3), colour: c, width: w)
        case .line: return Mark(kind: .line(a, b, dashed: state.lineDashed, cap: state.lineCap), colour: c, width: w)
        case .hide:
            let r = Geometry.box(from: MarkPoint(Double(a.x), Double(a.y)), to: MarkPoint(Double(b.x), Double(b.y)))
            var m = Mark(kind: .hide(CGRect(x: r.x, y: r.y, width: r.width, height: r.height)), colour: .clear, width: 0)
            m.hideStyle = state.hideStyle
            return m
        case .focus:
            // Spotlight: the frame dragged. Magnifier (0.44): the drag runs from the spot to where the lens goes —
            // a click or a short drag puts it over the spot, as wide as the drag; a longer one beside it, with a line to the spot.
            let rect: CGRect
            var spot: CGPoint?
            if state.focusKind == .magnifier {
                let l = LensRule.place(spot: (Double(a.x), Double(a.y)), end: (Double(b.x), Double(b.y)), picture: (Double(bounds.width), Double(bounds.height)))
                let rad = CGFloat(l.radius)
                rect = CGRect(x: CGFloat(l.centre.x) - rad, y: CGFloat(l.centre.y) - rad, width: rad * 2, height: rad * 2)
                if l.beside { spot = a }
            } else {
                let r = Geometry.box(from: MarkPoint(Double(a.x), Double(a.y)), to: MarkPoint(Double(b.x), Double(b.y)))
                rect = CGRect(x: r.x, y: r.y, width: r.width, height: r.height)
            }
            var m = Mark(kind: .rect(rect, filled: false, rounded: true), colour: state.colours[.focus]?.ns ?? MarkColour.black.ns, width: 3)
            m.focus = state.focusKind
            m.tip = spot
            return m
        case .rectangle:
            let r = Geometry.box(from: MarkPoint(Double(a.x), Double(a.y)), to: MarkPoint(Double(b.x), Double(b.y)))
            var m = Mark(kind: .rect(CGRect(x: r.x, y: r.y, width: r.width, height: r.height), filled: state.rectFilled, rounded: state.rectRounded), colour: c, width: w)
            m.corner = CGFloat(state.rectCorner)
            m.fill = CGFloat(state.rectFillPercent / 100)
            return m
        default:
            var pts: [CGPoint] = []
            if case .pen(let old)? = draft?.kind { pts = old }
            if let last = pts.last { if hypot(last.x - b.x, last.y - b.y) >= 1.5 { pts.append(b) } } else { pts = [a] }
            if state.penMarker {   // 0.43: Marker
                var m = Mark(kind: .pen(pts), colour: c, width: CGFloat(MarkerRule.width(penPoints: Double(w))))
                m.marker = true
                return m
            }
            return Mark(kind: .pen(pts), colour: c, width: w)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let p = viewPoint(event)
        guard let drag else { return }
        func once() { if !didCheckpoint { state.checkpoint(); didCheckpoint = true } }
        switch drag {
        case .pan(let from, let startPan):
            let q = convert(event.locationInWindow, from: nil)
            pan = CGPoint(x: startPan.x + q.x - from.x, y: startPan.y + q.y - from.y)
            clampPan()
        case .zoomFrame:
            zoomDraft = CGRect(x: min(start.x, p.x), y: min(start.y, p.y), width: abs(p.x - start.x), height: abs(p.y - start.y))
        case .draw:
            let straight = event.modifierFlags.contains(.shift) && (state.tool == .arrow || state.tool == .line)
            draft = makeDraft(from: start, to: straight ? Snap.toStep(from: start, to: p) : p)
            if straight, case .arrow(let a, let b, _)? = draft?.kind { draft?.kind = .arrow(a, b, bend: 0) }
        case .move(let s, let original):
            guard abs(p.x - s.x) + abs(p.y - s.y) > 2 || didCheckpoint else { return }
            once()
            var d = CGSize(width: p.x - s.x, height: p.y - s.y)
            // 0.43: line-up guides — left, middle or right (top, middle, bottom) lock onto another mark's within 4 points.
            guideX = nil; guideY = nil
            if !event.modifierFlags.contains(.command) {   // ⌘ while moving: no locking
                let f = original.moved(by: d).frame
                let others = state.marks.filter { $0.id != original.id && $0.focus != .spotlight }.map(\.frame)
                let tol = Double(4 / zoom)
                if let g = AlignGuide.snap(moving: [f.minX, f.midX, f.maxX].map(Double.init), others: others.map { [$0.minX, $0.midX, $0.maxX].map(Double.init) }, tolerance: tol) {
                    d.width += CGFloat(g.shift); guideX = CGFloat(g.at)
                }
                if let g = AlignGuide.snap(moving: [f.minY, f.midY, f.maxY].map(Double.init), others: others.map { [$0.minY, $0.midY, $0.maxY].map(Double.init) }, tolerance: tol) {
                    d.height += CGFloat(g.shift); guideY = CGFloat(g.at)
                }
            }
            replace(original.moved(by: d))
        case .handle(let h, let original, _):
            once()
            var q = p
            if event.modifierFlags.contains(.shift), case .end(let i) = h {
                switch original.kind {
                case .arrow(let a, let b, _), .line(let a, let b, _, _): q = Snap.toStep(from: i == 0 ? b : a, to: p)
                default: break
                }
            }
            var changed = applyHandle(h, to: original, at: q)
            if event.modifierFlags.contains(.shift), case .end = h, case .arrow(let a, let b, _) = changed.kind { changed.kind = .arrow(a, b, bend: 0) }   // Shift = straight
            replace(changed)
        case .cropHandle(let h):
            once()
            let r = CropRule.drag(h, current: tuple(cropFrame), to: MarkPoint(Double(p.x), Double(p.y)), bounds: (Double(bounds.width), Double(bounds.height)))
            state.crop = CGRect(x: r.x, y: r.y, width: r.width, height: r.height)
        case .infoNew:
            infoLine = hypot(p.x - start.x, p.y - start.y) >= CGFloat(InfoBoxRule.minLine) ? (start, p) : nil
        case .cropNew:
            let r = CropRule.rect(from: MarkPoint(Double(start.x), Double(start.y)), to: MarkPoint(Double(p.x), Double(p.y)), bounds: (Double(bounds.width), Double(bounds.height)))
            cropDraft = r.map { CGRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) }
        }
        needsDisplay = true
    }

    /// 0.25.2: a drag or text box still open — the picture is not finished changing yet.
    var isBusy: Bool { drag != nil || draft != nil || cropDraft != nil }
    override func mouseUp(with event: NSEvent) {
        defer { drag = nil; draft = nil; cropDraft = nil; zoomDraft = nil; guideX = nil; guideY = nil; needsDisplay = true; window?.invalidateCursorRects(for: self) }
        let p = viewPoint(event)
        switch drag {
        case .zoomFrame?:
            if let z = zoomDraft, z.width > 8, z.height > 8 { zoomTo(z) }
            else { setZoom(event.modifierFlags.contains(.option) ? zoom / 2 : zoom * 2, about: convert(event.locationInWindow, from: nil)) }
        case .draw?:
            guard let d = draft else { return }
            if state.tool == .pen {
                if case .pen(let pts) = d.kind, pts.count >= 2 { state.add(d) }
            } else if d.focus == .magnifier {
                state.add(d)
            } else if Geometry.isRealDrag(from: MarkPoint(Double(start.x), Double(start.y)), to: MarkPoint(Double(p.x), Double(p.y))) {
                state.add(d)
            }
        case .cropNew?:
            if let c = cropDraft { state.checkpoint(); state.crop = c }
        case .infoNew?:
            infoLine = nil
            // A real drag: the line points where it started and the box sits where it ended. A click: a box without a line.
            if hypot(p.x - start.x, p.y - start.y) >= CGFloat(InfoBoxRule.minLine) { beginInfo(at: p, tip: start) }
            else { beginInfo(at: start, tip: nil) }
        default: break
        }
    }

    private func tuple(_ r: CGRect) -> (x: Double, y: Double, width: Double, height: Double) { (Double(r.minX), Double(r.minY), Double(r.width), Double(r.height)) }

    private func replace(_ m: Mark) {
        if let i = state.marks.firstIndex(where: { $0.id == m.id }) { state.marks[i] = m }
    }

    private func applyHandle(_ h: HandleKind, to original: Mark, at p: CGPoint) -> Mark {
        var m = original
        switch (h, original.kind) {
        case (.end(let i), .arrow(let a, let b, let k)): m.kind = i == 0 ? .arrow(p, b, bend: k) : .arrow(a, p, bend: k)
        case (.bend, .arrow(let a, let b, _)): m.kind = .arrow(a, b, bend: Mark.bend(a: a, b: b, middleAt: p))
        case (.end(let i), .line(let a, let b, let d, let c)): m.kind = i == 0 ? .line(p, b, dashed: d, cap: c) : .line(a, p, dashed: d, cap: c)
        case (.rotate, _):
            let c = original.centre
            var a = atan2(p.x - c.x, -(p.y - c.y))
            a = CGFloat(TextTurn.snapped(Double(a) * 180 / .pi) * .pi / 180)   // 0.42: text, 0.43: boxes too, turn in 15° steps
            m.angle = a
        case (.box(let ch), .rect(let r, let f, let ro)):
            // Work in the rectangle's own (unturned) frame, then keep the opposite corner where it was.
            let c = original.centre
            let local = original.angle == 0 ? p : { let q = Geometry.rotate(MarkPoint(Double(p.x), Double(p.y)), around: MarkPoint(Double(c.x), Double(c.y)), by: -Double(original.angle)); return CGPoint(x: q.x, y: q.y) }()
            let nr = resizedRect(r, ch, to: local)
            m.kind = .rect(nr, filled: f, rounded: ro)
            if original.angle != 0 {
                // The opposite corner (or side) must not move on the screen.
                let anchor = handlePoint(opposite(ch), in: r)
                let before = turn(anchor, original)
                let after = turn(handlePoint(opposite(ch), in: nr), m)
                m = m.moved(by: CGSize(width: before.x - after.x, height: before.y - after.y))
            }
        case (.box(let ch), .hide(let r)): m.kind = .hide(resizedRect(r, ch, to: p))
        case (.scale, .text(let o, let s, let sz, let b, let bx)):
            let c = original.centre
            let startD = max(1, hypot(handles(of: original).first { $0.0 == .scale }!.1.x - c.x, handles(of: original).first { $0.0 == .scale }!.1.y - c.y))
            let k = max(0.3, hypot(p.x - c.x, p.y - c.y) / startD)
            let newSize = max(8, sz * k)
            // Keep the middle where it was.
            let newFrame = CGRect(origin: o, size: Mark.textSizeNeeded(s, size: newSize, bold: b, box: bx))
            let no = CGPoint(x: c.x - newFrame.width / 2, y: c.y - newFrame.height / 2)
            m.kind = .text(origin: no, s, size: newSize, bold: b, box: bx)
        case (.end(1), .text) where original.info: m.tip = p
        case (.end(1), .rect) where original.focus == .magnifier:
            let q = LensRule.onPicture((Double(p.x), Double(p.y)), picture: (Double(bounds.width), Double(bounds.height)))
            m.tip = CGPoint(x: q.x, y: q.y)
        case (.scale, .counter(let c, let l, _)): m.kind = .counter(centre: c, label: l, radius: max(6, hypot(p.x - c.x, p.y - c.y) - 4))
        default: break
        }
        return m
    }

    /// The rectangle with one handle dragged to `local` (at least 6 points either way).
    private func resizedRect(_ r: CGRect, _ ch: CropHandle, to local: CGPoint) -> CGRect {
        let minS: CGFloat = 6
        switch ch {
        case .topLeft: return CGRect(x: min(local.x, r.maxX - minS), y: min(local.y, r.maxY - minS), width: 0, height: 0).with(maxX: r.maxX, maxY: r.maxY)
        case .top: return CGRect(x: r.minX, y: min(local.y, r.maxY - minS), width: 0, height: 0).with(maxX: r.maxX, maxY: r.maxY)
        case .topRight: return CGRect(x: r.minX, y: min(local.y, r.maxY - minS), width: 0, height: 0).with(maxX: max(local.x, r.minX + minS), maxY: r.maxY)
        case .right: return CGRect(x: r.minX, y: r.minY, width: 0, height: 0).with(maxX: max(local.x, r.minX + minS), maxY: r.maxY)
        case .bottomRight: return CGRect(x: r.minX, y: r.minY, width: 0, height: 0).with(maxX: max(local.x, r.minX + minS), maxY: max(local.y, r.minY + minS))
        case .bottom: return CGRect(x: r.minX, y: r.minY, width: 0, height: 0).with(maxX: r.maxX, maxY: max(local.y, r.minY + minS))
        case .bottomLeft: return CGRect(x: min(local.x, r.maxX - minS), y: r.minY, width: 0, height: 0).with(maxX: r.maxX, maxY: max(local.y, r.minY + minS))
        case .left: return CGRect(x: min(local.x, r.maxX - minS), y: r.minY, width: 0, height: 0).with(maxX: r.maxX, maxY: r.maxY)
        }
    }

    private func opposite(_ h: CropHandle) -> CropHandle {
        switch h {
        case .topLeft: return .bottomRight; case .top: return .bottom; case .topRight: return .bottomLeft; case .right: return .left
        case .bottomRight: return .topLeft; case .bottom: return .top; case .bottomLeft: return .topRight; case .left: return .right
        }
    }

    // MARK: Text

    private func beginText(at p: CGPoint) {
        let size = CGFloat(TextSizing.points(state.textSize, followsPicture: state.textFollows, pictureWidth: Double(bounds.width)))
        let words = state.armedWords ?? ""
        state.armedWords = nil
        state.selection = nil   // 0.44.1: a new text is not the one changed before (its sizes and Turn are the next text's again)
        openTextBox(at: p, size: size, bold: state.textBold, box: state.textBox, colour: state.colour.ns, words: words,
                    angle: CGFloat(state.textAngle * .pi / 180))
    }

    /// 0.30: an Info box opens for typing; its line (if any) points at `tip`.
    private func beginInfo(at p: CGPoint, tip: CGPoint?) {
        let size = CGFloat(TextSizing.points(state.textSize, followsPicture: state.textFollows, pictureWidth: Double(bounds.width)))
        openTextBox(at: p, size: size, bold: false, box: true, colour: state.colour.ns, words: "", info: true, tip: tip)
    }
    private var infoLine: (from: CGPoint, to: CGPoint)?

    /// Double-click on a text mark: the same box as for new text, filled with the old words.
    private func beginEditing(_ m: Mark) {
        guard case .text(let o, let s, let size, let bold, let box) = m.kind else { return }
        state.selection = m.id
        editingID = m.id
        openTextBox(at: o, size: size, bold: bold, box: box, colour: m.colour, words: s, info: m.info, tip: m.tip, angle: m.angle)
    }

    private func openTextBox(at p: CGPoint, size: CGFloat, bold: Bool, box: Bool, colour c: NSColor, words: String, info: Bool = false, tip: CGPoint? = nil, angle: CGFloat = 0) {
        typingAngle = info ? 0 : angle   // 0.43: the box is turned while you type, as the text will be
        let pad = Mark.textPad(box: box)
        // 0.42: the box starts about two letters wide and grows with the words (was the whole rest of the picture).
        let width = max(60, bounds.width - p.x - 4)
        textRoom = width
        let start = TextBoxWidth.width(textWidth: 0, fontSize: Double(size), pad: Double(pad), room: Double(width))
        let tv = MarkTextView(frame: NSRect(x: p.x, y: p.y, width: CGFloat(start), height: size * 1.3 + pad * 2))
        tv.isRichText = false
        tv.allowsUndo = true
        tv.font = Mark.textFont(size: size, bold: bold)
        tv.drawsBackground = box && !info   // the Info box is drawn by the canvas under the words
        if box && !info { tv.backgroundColor = c }
        tv.textColor = info ? MarkDrawing.infoInk(c) : box ? MarkDrawing.contrast(c) : c
        tv.insertionPointColor = tv.textColor ?? c
        tv.textContainerInset = NSSize(width: pad, height: pad)
        tv.textContainer?.lineFragmentPadding = 0
        tv.textContainer?.widthTracksTextView = false
        tv.textContainer?.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.delegate = self
        tv.onCommit = { [weak self] in self?.commitText() }
        tv.onDrop = { [weak self] in self?.dropText() }
        tv.setAccessibilityIdentifier("text-edit")
        tv.wantsLayer = true
        pendingText = (size, bold, box, c, info, tip)
        addSubview(tv)
        textView = tv
        window?.makeFirstResponder(tv)
        if !words.isEmpty {
            tv.string = words
            tv.setSelectedRange(NSRange(location: (words as NSString).length, length: 0))
        }
        textDidChange(Notification(name: NSText.didChangeNotification))
        needsDisplay = true
    }
    /// Room to the picture's right edge for the open text box; the words wrap there.
    private var textRoom: CGFloat = 60
    private var pendingText: (size: CGFloat, bold: Bool, box: Bool, colour: NSColor, info: Bool, tip: CGPoint?)?

    func textDidChange(_ notification: Notification) {
        guard let tv = textView, let lm = tv.layoutManager, let tc = tv.textContainer else { return }
        lm.ensureLayout(for: tc)
        let pad = Mark.textPad(box: pendingText?.box ?? false)
        let used = lm.usedRect(for: tc)
        let h = max(used.height + pad * 2, (pendingText?.size ?? 18) * 1.3)
        let w = TextBoxWidth.width(textWidth: Double(used.width), fontSize: Double(pendingText?.size ?? 18), pad: Double(pad), room: Double(textRoom))
        tv.setFrameSize(NSSize(width: CGFloat(w), height: h))
        turnTypingBox()
        needsDisplay = true
    }

    /// 0.43: turns the open text box round its middle by `typingAngle` (its layer only; the frame stays the unturned box).
    private func turnTypingBox() {
        textView?.turn = typingAngle * TypingTurn.sign
        DispatchQueue.main.async { [weak self] in self?.textView?.applyTurn() }
    }

    func commitText() {
        guard let tv = textView, let pt = pendingText else { return }
        let s = tv.string.trimmingCharacters(in: .whitespacesAndNewlines)
        let origin = tv.frame.origin
        typingAngle = 0
        let oldWords: String? = editingID.flatMap { id in state.marks.first { $0.id == id } }.flatMap { if case .text(_, let w, _, _, _) = $0.kind { return w }; return nil }
        if !s.isEmpty, !pt.info, oldWords.map({ TextEditRule.outcome(old: $0, typed: tv.string) != .unchanged }) ?? true {
            state.recentWords = RecentWords.adding(s, to: state.recentWords)   // 0.43: Recent (never Info boxes)
        }
        tv.removeFromSuperview()
        textView = nil
        window?.makeFirstResponder(self)
        if let id = editingID {
            // Changing the words of a mark that is already there: one undo step; empty words remove the mark.
            editingID = nil
            if state.tool != .select { state.selection = nil }   // 0.44.1: with the Text tool, done = nothing selected (bar back to the next text's choices)
            if let i = state.marks.firstIndex(where: { $0.id == id }), case .text(let o, let old, let size, let bold, let box) = state.marks[i].kind {
                switch TextEditRule.outcome(old: old, typed: tv.string) {
                case .unchanged: break
                case .change(let words):
                    state.checkpoint()
                    state.marks[i].kind = .text(origin: o, words, size: size, bold: bold, box: box)
                case .remove:
                    state.checkpoint()
                    state.marks.remove(at: i)
                    state.selection = nil
                }
            }
            needsDisplay = true
            return
        }
        if !s.isEmpty {
            var m = Mark(kind: .text(origin: origin, s, size: pt.size, bold: pt.bold, box: pt.box), colour: pt.colour)
            m.info = pt.info; m.tip = pt.tip
            if !pt.info { m.outline = state.textOutline && !pt.box }
            if !pt.info { m.angle = CGFloat(state.textAngle * .pi / 180) }   // 0.42: the Turn choice
            state.add(m)
        }
        needsDisplay = true
    }

    func dropText() {
        if editingID != nil, state.tool != .select { state.selection = nil }   // 0.44.1: as when finishing
        editingID = nil
        typingAngle = 0
        textView?.removeFromSuperview()
        textView = nil
        window?.makeFirstResponder(self)
        needsDisplay = true
    }

    // MARK: Zoom and pan

    /// A mouse position on the picture itself (the view's zoom and shift taken away).
    private func viewPoint(_ event: NSEvent) -> CGPoint {
        let q = convert(event.locationInWindow, from: nil)
        return CGPoint(x: (q.x - pan.x) / zoom, y: (q.y - pan.y) / zoom)
    }

    private func clampPan() {
        pan.x = min(0, max(bounds.width * (1 - zoom), pan.x))
        pan.y = min(0, max(bounds.height * (1 - zoom), pan.y))
    }

    func resetView() { zoom = 1; pan = .zero; needsDisplay = true; window?.invalidateCursorRects(for: self) }

    /// Zooms to `z` (1 to 16 times), keeping the spot under `anchor` (view points) where it is.
    func setZoom(_ z: CGFloat, about anchor: CGPoint? = nil) {
        if isEditingText { commitText() }
        let a = anchor ?? CGPoint(x: bounds.midX, y: bounds.midY)
        let content = CGPoint(x: (a.x - pan.x) / zoom, y: (a.y - pan.y) / zoom)
        zoom = min(16, max(1, z))
        pan = CGPoint(x: a.x - content.x * zoom, y: a.y - content.y * zoom)
        clampPan()
        needsDisplay = true
        window?.invalidateCursorRects(for: self)
    }

    /// Zooms so that `r` (picture points) fills the view.
    private func zoomTo(_ r: CGRect) {
        let z = min(16, max(1, min(bounds.width / r.width, bounds.height / r.height)))
        zoom = z
        pan = CGPoint(x: -r.midX * z + bounds.width / 2, y: -r.midY * z + bounds.height / 2)
        clampPan()
    }

    override func magnify(with event: NSEvent) {
        setZoom(zoom * (1 + event.magnification), about: convert(event.locationInWindow, from: nil))
    }

    /// Two fingers (or the wheel) move the picture when it is zoomed in; ⌘ or ⌥ with the wheel zooms.
    override func scrollWheel(with event: NSEvent) {
        if event.modifierFlags.contains(.command) || event.modifierFlags.contains(.option) {
            setZoom(zoom * (1 + event.scrollingDeltaY * 0.01), about: convert(event.locationInWindow, from: nil))
        } else if zoom > 1 {
            pan.x += event.scrollingDeltaX; pan.y += event.scrollingDeltaY
            clampPan(); needsDisplay = true
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection([.command, .control, .option]) == .command, !isEditingText else { return super.performKeyEquivalent(with: event) }
        // The bottom row's keys live here, so they work in the picture window and also when a button is switched off.
        let shift = event.modifierFlags.contains(.shift)
        switch (event.charactersIgnoringModifiers?.lowercased(), shift) {
        case ("i", false): state.onSend(); return true
        case ("i", true): state.onSendPhotos(); return true
        case ("m", true): state.onQuickSend(); return true
        case ("s", false): state.onSave(); return true
        case ("b", false): state.beautify.toggle(); return true
        case ("p", false): state.onPin(); return true
        case ("w", false): state.onCancel(); return true
        default: break
        }
        switch event.charactersIgnoringModifiers {
        case "=", "+": setZoom(zoom * 1.5); return true
        case "-": setZoom(zoom / 1.5); return true
        case "0": resetView(); return true
        case "d": state.duplicateSelected(); return true
        default: return super.performKeyEquivalent(with: event)
        }
    }

    override func keyUp(with event: NSEvent) {
        if event.keyCode == 49 { spaceDown = false; return }
        super.keyUp(with: event)
    }

    // MARK: Undo and keys

    func undoLast() {
        if isEditingText { dropText(); return }
        state.undo()
    }
    func redoLast() { if !isEditingText { state.redo() } }

    /// Esc, step by step: finish a text being typed (0.45: keeps the words); leave the tool; let go of the mark; then close.
    func escape() {
        if isEditingText { commitText(); return }
        if state.armedWords != nil { state.armedWords = nil; return }
        if state.finished { state.onCancel(); return }
        if state.tool != .select { state.select(.select); return }
        if state.selection != nil { state.selection = nil; return }
        state.onCancel()
    }

    override func keyDown(with event: NSEvent) {
        let mods = event.modifierFlags.intersection([.command, .control, .option])
        if event.keyCode == 53 { escape(); return }
        if event.keyCode == 49, mods.isEmpty { spaceDown = true; return }   // Space + drag moves the picture
        if event.keyCode == 36 || event.keyCode == 76 { state.onDone(); return }
        if mods.isEmpty, event.keyCode == 51 || event.keyCode == 117 { state.removeSelected(); return }
        if mods.isEmpty, [123, 124, 125, 126].contains(event.keyCode), let sel = state.selectedMark {
            let step: CGFloat = event.modifierFlags.contains(.shift) ? 10 : 1
            let d: CGSize = event.keyCode == 123 ? CGSize(width: -step, height: 0) : event.keyCode == 124 ? CGSize(width: step, height: 0)
                : event.keyCode == 125 ? CGSize(width: 0, height: step) : CGSize(width: 0, height: -step)
            state.editSelected { $0 = sel.moved(by: d) }
            return
        }
        // 0.42: [ and ] turn text 15° (the selected text, or the next one with the Text tool). On a Swedish or German
        // keyboard they are typed with Option (⌥8, ⌥9 / ⌥⇧8), so the typed character counts, Option allowed.
        if mods.subtracting(.option).isEmpty, state.barTool == .text || state.selectedMark?.canRotate == true, let ch = event.characters, ch == "[" || ch == "]" {
            state.turnText(by: ch == "]" ? 1 : -1); return
        }
        if mods.isEmpty, let c = event.charactersIgnoringModifiers?.lowercased() {
            let map: [String: Tool] = ["a": .arrow, "r": .rectangle, "t": .text, "n": .counter, "p": .pen, "l": .line, "c": .crop, "v": .select, "h": .pan, "z": .zoom, "b": .hide, "i": .info, "f": .focus]
            if let t = map[c] { state.select(t); return }
            // 1–6: the six colours, 7 8 9: thin, medium, thick — for the tool in use or the selected mark.
            if let n = Int(c), (1...9).contains(n) {
                let t = state.barTool
                if n <= 6, t.hasColour { state.setColour(MarkColour.allCases[n - 1]); return }
                if n >= 7, t.hasThickness || t == .counter { state.setThickness(Thickness.allCases[n - 7]); return }
                NSSound.beep(); return
            }
            if c == "+" || c == "=" { setZoom(zoom * 1.5); return }
            if c == "-" { setZoom(zoom / 1.5); return }
            if c == "0" { resetView(); return }
        }
        super.keyDown(with: event)
    }

    // The standard Edit menu items reach us through the responder chain.
    @objc func copy(_ sender: Any?) { state.onDone() }
    @objc func undo(_ sender: Any?) { undoLast() }
    @objc func redo(_ sender: Any?) { redoLast() }
}

private extension CGRect {
    /// A rectangle from this one's top left corner to the given bottom right corner.
    func with(maxX: CGFloat, maxY: CGFloat) -> CGRect { CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY) }
}

/// 0.43: which way the typing box's layer turns so it matches the finished text (checked on screen, 17 Dec 2026).
enum TypingTurn { static let sign: CGFloat = 1 }

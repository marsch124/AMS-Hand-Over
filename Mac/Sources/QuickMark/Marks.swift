import AppKit
import SwiftUI
import CoreImage
import QuickMarkCore

enum Tool: String, CaseIterable, Identifiable {
    case select, pan, zoom, arrow, rectangle, line, pen, text, info, counter, crop, hide, focus
    var id: String { rawValue }
    var title: String {
        switch self {
        case .select: return "Select"
        case .pan: return "Pan"
        case .hide: return "Hide"
        case .info: return "Info box"
        case .focus: return "Focus"
        default: return rawValue.capitalized
        }
    }
    /// The key that picks the tool. Select is picked by Esc (and V).
    var key: String {
        switch self {
        case .select: return "V"
        case .pan: return "H"
        case .zoom: return "Z"
        case .arrow: return "A"
        case .rectangle: return "R"
        case .line: return "L"
        case .pen: return "P"
        case .text: return "T"
        case .info: return "I"
        case .counter: return "N"
        case .crop: return "C"
        case .hide: return "B"
        case .focus: return "F"
        }
    }
    var symbol: String {
        switch self {
        case .select: return "cursorarrow"
        case .pan: return "hand.draw"
        case .zoom: return "plus.magnifyingglass"
        case .arrow: return "arrow.up.right"
        case .rectangle: return "rectangle"
        case .line: return "line.diagonal"
        case .pen: return "scribble"
        case .text: return "textformat"
        case .info: return "text.bubble"
        case .counter: return "1.circle"
        case .crop: return "crop"
        case .hide: return "eye.slash"
        case .focus: return "scope"
        }
    }
    /// One plain line for the label that shows while the pointer rests on the tool's symbol.
    var tip: String {
        switch self {
        case .select: return "Click a mark; drag moves it, Option-drag copies, \u{2318}D duplicates, Delete removes, double-click a text changes it. Esc picks this tool too."
        case .pan: return "Drag to move a zoomed picture. Space + drag does the same with every tool."
        case .zoom: return "Click to zoom in, Option-click to zoom out, drag a frame to zoom to it."
        case .arrow: return "Drag to draw an arrow. The orange handle bends it."
        case .rectangle: return "Drag to draw a box round something."
        case .line: return "Drag to draw a straight line."
        case .pen: return "Draw freely; the line is smoothed."
        case .text: return "Click on the picture and type."
        case .info: return "Drag from the thing to where the box should sit, then type. A click puts a box without a line."
        case .counter: return "Each click puts the next numbered circle."
        case .crop: return "Drag over the part of the picture to keep."
        case .hide: return "Drag over what should not be readable."
        case .focus: return "Spotlight: drag a frame, the rest gets darker. Magnifier: drag from a spot to where the lens goes \u{2014} it shows the spot twice as big, with a thin line to it. A click puts the lens on the spot."
        }
    }
    /// Tools that draw a mark have a colour of their own.
    var hasColour: Bool { self != .select && self != .crop && self != .pan && self != .zoom && self != .hide && self != .focus }
    /// Every tool but Select can be switched off in the bar's top row (Settings); its key still works.
    var hasBarSwitch: Bool { self != .select }
    var hasThickness: Bool { [.arrow, .rectangle, .line, .pen].contains(self) }
    var defaultColour: MarkColour {
        switch self {
        case .arrow: return .red
        case .rectangle: return .orange
        case .text: return .blue
        case .info: return .orange
        case .line: return .black
        case .pen: return .green
        case .counter: return .red
        default: return .red
        }
    }
    var paletteColour: Color {
        switch self {
        case .arrow: return QMPalette.arrow
        case .rectangle: return QMPalette.box
        case .text: return QMPalette.text
        case .info: return QMPalette.info
        case .line: return QMPalette.line
        case .pen: return QMPalette.pen
        case .counter: return QMPalette.counter
        case .crop: return QMPalette.crop
        case .hide: return QMPalette.hide
        case .focus: return QMPalette.focus
        case .select: return Color.primary
        case .pan: return QMPalette.guide
        case .zoom: return QMPalette.news
        }
    }
}

/// One thing drawn on the picture. Positions are in points from the top left of the picture.
struct Mark: Identifiable {
    enum Kind {
        /// A curved arrow: `bend` is how far the middle of the curve is pushed sideways (0 = straight), in chord lengths.
        case arrow(CGPoint, CGPoint, bend: CGFloat)
        case rect(CGRect, filled: Bool, rounded: Bool)
        case line(CGPoint, CGPoint, dashed: Bool, cap: LineCap)
        case pen([CGPoint])
        case text(origin: CGPoint, String, size: CGFloat, bold: Bool, box: Bool)
        case counter(centre: CGPoint, label: String, radius: CGFloat)
        /// Coarse blocks of the picture underneath (a mosaic, not a blur).
        case hide(CGRect)
    }
    var id = UUID()
    var kind: Kind
    var colour: NSColor
    var width: CGFloat = 4
    /// Turn in radians round the middle (rectangles and text only).
    var angle: CGFloat = 0
    /// 0.26: corner radius in points for a rounded rectangle (his own size, 2…80).
    var corner: CGFloat = 12
    /// 0.27: strength of the see-through fill, 0…1 (was always 0.25).
    var fill: CGFloat = 0.25
    /// 0.30: an Info box — a text mark drawn as a see-through tinted box with a thin edge (his sketch, 11 Dec 2026).
    var info = false
    /// 0.30: where the Info box's thin line points (picture points); nil = a box without a line.
    /// 0.44: on a Magnifier, the spot it shows (the lens may sit beside it, with a thin line); nil = the spot under its middle.
    var tip: CGPoint?
    /// 0.43: text with an edge round its letters (white, or dark round light colours) instead of a box.
    var outline = false
    /// 0.43: a pen stroke drawn as a see-through Marker.
    var marker = false
    /// 0.43: a rectangle that is a Focus mark (spotlight or magnifier), not a box.
    var focus: FocusKind?
    /// 0.43: how a Hide mark makes its spot unreadable.
    var hideStyle: HideStyle = .mosaic

    // MARK: Shape facts

    static func textFont(size: CGFloat, bold: Bool) -> NSFont { NSFont.systemFont(ofSize: size, weight: bold ? .bold : .regular) }
    static func textPad(box: Bool) -> CGFloat { box ? 4 : 0 }

    static func textSizeNeeded(_ s: String, size: CGFloat, bold: Bool, box: Bool) -> CGSize {
        let r = (s as NSString).boundingRect(with: CGSize(width: 10_000, height: 10_000), options: [.usesLineFragmentOrigin],
                                             attributes: [.font: textFont(size: size, bold: bold)])
        let pad = textPad(box: box) * 2
        return CGSize(width: ceil(r.width) + pad, height: ceil(r.height) + pad)
    }

    /// The frame before turning. Pen and lines: the box round the points.
    var frame: CGRect {
        switch kind {
        case .arrow(let a, let b, let k):
            let pts = Self.curvePoints(a, b, k)
            return Self.box(pts)
        case .line(let a, let b, _, _):
            return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
        case .rect(let r, _, _): return r
        case .pen(let pts):
            guard let f = pts.first else { return .zero }
            var minX = f.x, maxX = f.x, minY = f.y, maxY = f.y
            for p in pts { minX = min(minX, p.x); maxX = max(maxX, p.x); minY = min(minY, p.y); maxY = max(maxY, p.y) }
            return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
        case .text(let o, let s, let size, let bold, let box):
            return CGRect(origin: o, size: Self.textSizeNeeded(s, size: size, bold: bold, box: box))
        case .counter(let c, _, let r): return CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
        case .hide(let r): return r
        }
    }
    var centre: CGPoint { CGPoint(x: frame.midX, y: frame.midY) }
    var canRotate: Bool {
        if info || focus != nil { return false }   // the line would no longer meet the box; a spotlight or lens stays straight
        switch kind { case .rect, .text: return true; default: return false }
    }

    func moved(by d: CGSize) -> Mark {
        var m = self
        func mv(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + d.width, y: p.y + d.height) }
        switch kind {
        case .arrow(let a, let b, let k): m.kind = .arrow(mv(a), mv(b), bend: k)
        case .rect(let r, let f, let ro): m.kind = .rect(r.offsetBy(dx: d.width, dy: d.height), filled: f, rounded: ro)
        case .line(let a, let b, let da, let c): m.kind = .line(mv(a), mv(b), dashed: da, cap: c)
        case .pen(let pts): m.kind = .pen(pts.map(mv))
        case .text(let o, let s, let sz, let b, let bx): m.kind = .text(origin: mv(o), s, size: sz, bold: b, box: bx)
        case .counter(let c, let l, let r): m.kind = .counter(centre: mv(c), label: l, radius: r)
        case .hide(let r): m.kind = .hide(r.offsetBy(dx: d.width, dy: d.height))
        }
        if let t = tip, focus != .magnifier { m.tip = mv(t) }   // 0.44: moving a lens keeps the spot it shows
        return m
    }


    // MARK: Curved arrows

    /// The control point of the curve: the middle of the chord, pushed sideways by `bend` chord lengths.
    static func curveControl(_ a: CGPoint, _ b: CGPoint, _ k: CGFloat) -> CGPoint {
        CGPoint(x: (a.x + b.x) / 2 - k * (b.y - a.y), y: (a.y + b.y) / 2 + k * (b.x - a.x))
    }
    /// The curve sampled as a polyline (for the frame and for clicking).
    static func curvePoints(_ a: CGPoint, _ b: CGPoint, _ k: CGFloat) -> [CGPoint] {
        let c = curveControl(a, b, k)
        return (0...24).map { i in
            let t = CGFloat(i) / 24, u = 1 - t
            return CGPoint(x: u * u * a.x + 2 * u * t * c.x + t * t * b.x, y: u * u * a.y + 2 * u * t * c.y + t * t * b.y)
        }
    }
    /// Where the handle in the middle of the curve sits.
    static func curveMiddle(_ a: CGPoint, _ b: CGPoint, _ k: CGFloat) -> CGPoint {
        CGPoint(x: (a.x + b.x) / 2 - k / 2 * (b.y - a.y), y: (a.y + b.y) / 2 + k / 2 * (b.x - a.x))
    }
    /// The bend that puts the middle of the curve at `h`.
    static func bend(a: CGPoint, b: CGPoint, middleAt h: CGPoint) -> CGFloat {
        let dx = b.x - a.x, dy = b.y - a.y
        let len2 = dx * dx + dy * dy
        guard len2 > 1 else { return 0 }
        let mx = (a.x + b.x) / 2, my = (a.y + b.y) / 2
        return 2 * ((h.x - mx) * -dy + (h.y - my) * dx) / len2
    }
    /// Where an Info box's line leaves the box: the middle of the side that faces the point (a corner when it is diagonal).
    static func lineStart(_ r: CGRect, toward p: CGPoint) -> CGPoint {
        let q = InfoBoxRule.lineStart(box: (Double(r.minX), Double(r.minY), Double(r.width), Double(r.height)), tip: (Double(p.x), Double(p.y)))
        return CGPoint(x: q.x, y: q.y)
    }
    /// 0.44: where a Magnifier's line leaves its ring toward the spot; nil when the spot lies under the lens.
    static func lensLineStart(_ r: CGRect, toward p: CGPoint) -> CGPoint? {
        LensRule.lineStart(centre: (Double(r.midX), Double(r.midY)), radius: Double(min(r.width, r.height) / 2), spot: (Double(p.x), Double(p.y)))
            .map { CGPoint(x: $0.x, y: $0.y) }
    }
    static func box(_ pts: [CGPoint]) -> CGRect {
        guard let f = pts.first else { return .zero }
        var minX = f.x, maxX = f.x, minY = f.y, maxY = f.y
        for p in pts { minX = min(minX, p.x); maxX = max(maxX, p.x); minY = min(minY, p.y); maxY = max(maxY, p.y) }
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    // MARK: Clicking

    /// Is the point on this mark? Lines and outlines by their stroke (a few points either side), filled shapes, text and circles by area.
    func hit(_ point: CGPoint, tolerance t: CGFloat = 5) -> Bool {
        let p: CGPoint = angle == 0 ? point : {
            let q = Geometry.rotate(MarkPoint(Double(point.x), Double(point.y)), around: MarkPoint(Double(centre.x), Double(centre.y)), by: -Double(angle))
            return CGPoint(x: q.x, y: q.y)
        }()
        let mp = MarkPoint(Double(p.x), Double(p.y))
        func near(_ a: CGPoint, _ b: CGPoint) -> Bool {
            Geometry.distance(from: mp, toSegment: MarkPoint(Double(a.x), Double(a.y)), MarkPoint(Double(b.x), Double(b.y))) <= Double(t + width / 2)
        }
        switch kind {
        case .arrow(let a, let b, let k):
            let pts = Self.curvePoints(a, b, k)
            for i in 1..<pts.count where near(pts[i - 1], pts[i]) { return true }
            return false
        case .line(let a, let b, _, _): return near(a, b)
        case .rect(let r, let filled, _) where focus == .spotlight:
            let e = t + 6   // its edge is not drawn: a wider band along it catches the click
            return r.insetBy(dx: -e, dy: -e).contains(p) && !r.insetBy(dx: e, dy: e).contains(p)
        case .rect(let r, let filled, _):
            if focus == .magnifier {
                if r.insetBy(dx: -t, dy: -t).contains(p) { return true }
                if let tp = tip, let a = Self.lensLineStart(r, toward: tp) { return near(tp, a) }   // 0.44: its line too
                return false
            }
            if filled { return r.insetBy(dx: -t, dy: -t).contains(p) }
            return r.insetBy(dx: -(t + width / 2), dy: -(t + width / 2)).contains(p) && !r.insetBy(dx: t + width / 2, dy: t + width / 2).contains(p)
        case .pen(let pts):
            if pts.count == 1 { return near(pts[0], pts[0]) }
            for i in 1..<max(pts.count, 1) where near(pts[i - 1], pts[i]) { return true }
            return false
        case .text:
            if frame.insetBy(dx: -t, dy: -t).contains(p) { return true }
            if info, let tp = tip { return near(tp, Self.lineStart(frame, toward: tp)) }
            return false
        case .counter(let c, _, let r): return hypot(p.x - c.x, p.y - c.y) <= r + t
        case .hide(let r): return r.insetBy(dx: -t, dy: -t).contains(p)
        }
    }
}

enum MarkDrawing {
    /// Black on light colours, white on dark ones: what is written on a coloured background.
    static func contrast(_ c: NSColor) -> NSColor {
        let s = c.usingColorSpace(.sRGB) ?? c
        let lum = 0.299 * s.redComponent + 0.587 * s.greenComponent + 0.114 * s.blueComponent
        return lum > 0.62 ? NSColor(srgbRed: 0.05, green: 0.05, blue: 0.05, alpha: 1) : .white
    }

    private static func penPath(_ pts: [CGPoint]) -> NSBezierPath {
        let p = NSBezierPath()
        guard let first = pts.first else { return p }
        p.move(to: first)
        if pts.count == 1 { p.line(to: CGPoint(x: first.x + 0.01, y: first.y)); return p }
        if pts.count == 2 { p.line(to: pts[1]); return p }
        // Smoothed: curves through the middle of each pair, pulled towards the points.
        for i in 1..<(pts.count - 1) {
            let mid = CGPoint(x: (pts[i].x + pts[i + 1].x) / 2, y: (pts[i].y + pts[i + 1].y) / 2)
            let from = p.currentPoint
            p.curve(to: mid,
                    controlPoint1: CGPoint(x: from.x + (pts[i].x - from.x) * 2 / 3, y: from.y + (pts[i].y - from.y) * 2 / 3),
                    controlPoint2: CGPoint(x: mid.x + (pts[i].x - mid.x) * 2 / 3, y: mid.y + (pts[i].y - mid.y) * 2 / 3))
        }
        p.line(to: pts[pts.count - 1])
        return p
    }

    private static func strokeLine(_ a: CGPoint, _ b: CGPoint, width w: CGFloat, dashed: Bool) {
        let p = NSBezierPath()
        p.lineWidth = w
        p.lineCapStyle = dashed ? .butt : .round
        if dashed { p.setLineDash([w * 2.2, w * 1.8], count: 2, phase: 0) }
        p.move(to: a); p.line(to: b); p.stroke()
    }

    private static func drawCap(_ cap: LineCap, end: CGPoint, other: CGPoint, width w: CGFloat) {
        switch Geometry.capShape(cap, end: MarkPoint(Double(end.x), Double(end.y)), other: MarkPoint(Double(other.x), Double(other.y)), strokeWidth: Double(w)) {
        case .none: break
        case .dot(let c, let r): NSBezierPath(ovalIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)).fill()
        case .bar(let a, let b): strokeLine(CGPoint(x: a.x, y: a.y), CGPoint(x: b.x, y: b.y), width: w, dashed: false)
        }
    }

    /// Draws marks into the current graphics context, which must be flipped (origin top left).
    static func draw(_ marks: [Mark], base: CGImage? = nil, pointSize: CGSize = .zero) {
        // 0.43: spotlights first — one dark layer over the whole picture with a hole for each, so other marks stay bright.
        let spots = marks.compactMap { m -> CGRect? in if m.focus == .spotlight, case .rect(let r, _, _) = m.kind { return r }; return nil }
        if !spots.isEmpty, pointSize.width > 0, let cg = NSGraphicsContext.current?.cgContext {
            cg.saveGState()
            cg.beginTransparencyLayer(auxiliaryInfo: nil)
            NSColor.black.withAlphaComponent(CGFloat(FocusKind.dim)).setFill()
            CGRect(origin: .zero, size: pointSize).fill()
            cg.setBlendMode(.clear)
            for r in spots { NSBezierPath(roundedRect: r, xRadius: 8, yRadius: 8).fill() }
            cg.endTransparencyLayer()
            cg.restoreGState()
        }
        for mark in marks where mark.focus != .spotlight {
            NSGraphicsContext.saveGraphicsState()
            if mark.angle != 0 {
                let c = mark.centre
                let t = NSAffineTransform()
                t.translateX(by: c.x, yBy: c.y); t.rotate(byRadians: mark.angle); t.translateX(by: -c.x, yBy: -c.y)
                t.concat()
            }
            mark.colour.set()
            let w = mark.width
            switch mark.kind {
            case .rect(let r, _, _) where mark.focus == .magnifier:
                // 0.44: every other mark (not only Hide) is drawn again inside the lens, so whatever covers the spot covers it there too.
                drawLens(r, spot: mark.tip, colour: mark.colour, base: base, pointSize: pointSize, hides: marks.filter { $0.focus == nil })
            case .rect(let r, let filled, let rounded):
                let radius: CGFloat = rounded ? min(mark.corner, min(r.width, r.height) / 2) : 0
                let p = NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius)
                p.lineJoinStyle = .round
                if filled { mark.colour.withAlphaComponent(mark.fill).setFill(); p.fill() }
                p.lineWidth = w
                p.stroke()
            case .arrow(let a, let b, let k):
                let c = Mark.curveControl(a, b, k)
                func curve(to e: CGPoint, in line: NSBezierPath) {
                    line.curve(to: e, controlPoint1: CGPoint(x: a.x + (c.x - a.x) * 2 / 3, y: a.y + (c.y - a.y) * 2 / 3),
                               controlPoint2: CGPoint(x: e.x + (c.x - e.x) * 2 / 3, y: e.y + (c.y - e.y) * 2 / 3))
                }
                let line = NSBezierPath()
                line.lineWidth = w; line.lineCapStyle = .round; line.lineJoinStyle = .round
                line.move(to: a)
                // The head points along the end of the curve (from the control point to the tip).
                let from = (abs(k) < 0.0001 || hypot(c.x - b.x, c.y - b.y) < 1) ? a : c
                if let (l, r) = Geometry.arrowHead(from: MarkPoint(Double(from.x), Double(from.y)), to: MarkPoint(Double(b.x), Double(b.y)), strokeWidth: Double(w)) {
                    // The shaft stops at the middle of the head so the tip stays sharp.
                    curve(to: CGPoint(x: (l.x + r.x) / 2, y: (l.y + r.y) / 2), in: line)
                    line.stroke()
                    let head = NSBezierPath()
                    head.move(to: b)
                    head.line(to: CGPoint(x: l.x, y: l.y)); head.line(to: CGPoint(x: r.x, y: r.y)); head.close()
                    head.lineWidth = w * 0.5; head.lineJoinStyle = .round
                    head.fill(); head.stroke()
                } else { curve(to: b, in: line); line.stroke() }
            case .line(let a, let b, let dashed, let cap):
                strokeLine(a, b, width: w, dashed: dashed)
                drawCap(cap, end: b, other: a, width: w)
                drawCap(cap, end: a, other: b, width: w)
            case .pen(let pts) where mark.marker:
                // 0.43: a see-through Marker, multiplied onto the picture so the words under it stay dark.
                let p = penPath(pts)
                p.lineWidth = w; p.lineCapStyle = .round; p.lineJoinStyle = .round
                let cg = NSGraphicsContext.current?.cgContext
                cg?.setBlendMode(.multiply); cg?.setAlpha(CGFloat(MarkerRule.opacity))
                cg?.beginTransparencyLayer(auxiliaryInfo: nil)   // the stroke as one layer: crossings do not get darker
                mark.colour.setStroke(); p.stroke()
                cg?.endTransparencyLayer()
            case .pen(let pts):
                let p = penPath(pts)
                p.lineWidth = w; p.lineCapStyle = .round; p.lineJoinStyle = .round
                p.stroke()
            case .text(let o, let s, let size, let bold, let box) where mark.info:
                let sz = Mark.textSizeNeeded(s, size: size, bold: bold, box: true)
                let r = CGRect(origin: o, size: sz)
                drawInfoBox(r, tip: mark.tip, colour: mark.colour)
                let pad = Mark.textPad(box: true)
                (s as NSString).draw(at: CGPoint(x: o.x + pad, y: o.y + pad), withAttributes: [.font: Mark.textFont(size: size, bold: bold), .foregroundColor: infoInk(mark.colour)])
            case .text(let o, let s, let size, let bold, let box):
                let pad = Mark.textPad(box: box)
                var fg = mark.colour
                if box {
                    let sz = Mark.textSizeNeeded(s, size: size, bold: bold, box: true)
                    mark.colour.setFill()
                    NSBezierPath(roundedRect: CGRect(origin: o, size: sz), xRadius: 4, yRadius: 4).fill()
                    fg = contrast(mark.colour)
                } else if mark.outline {
                    // 0.43: an edge round the letters, so the words read on any picture without a box.
                    NSGraphicsContext.current?.cgContext.setLineJoin(.round)
                    (s as NSString).draw(at: CGPoint(x: o.x + pad, y: o.y + pad), withAttributes: [.font: Mark.textFont(size: size, bold: bold),
                        .strokeColor: contrast(mark.colour), .strokeWidth: 30, .foregroundColor: contrast(mark.colour)])
                }
                (s as NSString).draw(at: CGPoint(x: o.x + pad, y: o.y + pad), withAttributes: [.font: Mark.textFont(size: size, bold: bold), .foregroundColor: fg])
            case .hide(let r):
                switch mark.hideStyle {
                case .mosaic: if let base, pointSize.width > 0 { drawMosaic(r, base: base, pointSize: pointSize) }
                case .blur: if let base, pointSize.width > 0 { drawBlur(r, base: base, pointSize: pointSize) }
                case .solid: NSColor.black.setFill(); NSBezierPath(roundedRect: r, xRadius: 2, yRadius: 2).fill()
                }
            case .counter(let c, let label, let r):
                NSBezierPath(ovalIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)).fill()
                let font = NSFont.systemFont(ofSize: r * (label.count > 1 ? 0.95 : 1.15), weight: .bold)
                let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: contrast(mark.colour)]
                let sz = (label as NSString).size(withAttributes: attrs)
                (label as NSString).draw(at: CGPoint(x: c.x - sz.width / 2, y: c.y - sz.height / 2), withAttributes: attrs)
            }
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    // MARK: Info box

    /// The see-through box and its thin line (0.30): a frosted light layer, a light tint of the colour, a thin edge in the colour;
    /// the line runs from the side facing the point to the point, with a small dot there.
    static func drawInfoBox(_ r: CGRect, tip: CGPoint?, colour c: NSColor) {
        let edge = max(1.25, r.height / 22)
        if let t = tip {
            let a = Mark.lineStart(r, toward: t)
            let l = NSBezierPath(); l.lineWidth = edge; l.lineCapStyle = .round
            c.setStroke(); l.move(to: a); l.line(to: t); l.stroke()
            let d = edge * 2.2
            c.setFill(); NSBezierPath(ovalIn: CGRect(x: t.x - d, y: t.y - d, width: d * 2, height: d * 2)).fill()
        }
        let p = NSBezierPath(roundedRect: r, xRadius: 5, yRadius: 5)
        NSColor.white.withAlphaComponent(CGFloat(InfoBoxRule.frost)).setFill(); p.fill()
        c.withAlphaComponent(CGFloat(InfoBoxRule.tint)).setFill(); p.fill()
        p.lineWidth = edge; c.setStroke(); p.stroke()
    }
    /// The words in an Info box: the mark's colour, or near-black for light colours (yellow) so they stay readable.
    static func infoInk(_ c: NSColor) -> NSColor {
        let s = c.usingColorSpace(.sRGB) ?? c
        let lum = 0.299 * s.redComponent + 0.587 * s.greenComponent + 0.114 * s.blueComponent
        return lum > 0.62 ? NSColor(srgbRed: 0.12, green: 0.12, blue: 0.12, alpha: 1) : c.blended(withFraction: 0.25, of: .black) ?? c
    }

    // MARK: Hide (mosaic)

    /// The average colour of every block of the whole picture, kept for the last picture asked for.
    private final class MosaicGrid {
        let image: CGImage, block: Int, cols: Int, rows: Int
        var rgb: [UInt8]
        init?(_ image: CGImage) {
            self.image = image
            let w = image.width, h = image.height
            block = HideRule.blockSize(pictureWidth: w, pictureHeight: h)
            cols = (w + block - 1) / block; rows = (h + block - 1) / block
            rgb = [UInt8](repeating: 0, count: cols * rows * 3)
            guard w > 0, h > 0, let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
                  let data = ctx.data else { return nil }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            let px = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
            for cy in 0..<rows {
                for cx in 0..<cols {
                    var r = 0, g = 0, b = 0, n = 0
                    let x1 = min(w, (cx + 1) * block), y1 = min(h, (cy + 1) * block)
                    for y in (cy * block)..<y1 {
                        let row = y * w * 4
                        for x in (cx * block)..<x1 {
                            let i = row + x * 4
                            let a = Int(px[i + 3])
                            if a == 0 { continue }
                            r += Int(px[i]) * 255 / a; g += Int(px[i + 1]) * 255 / a; b += Int(px[i + 2]) * 255 / a; n += 1
                        }
                    }
                    let o = (cy * cols + cx) * 3
                    if n > 0 { rgb[o] = UInt8(r / n); rgb[o + 1] = UInt8(g / n); rgb[o + 2] = UInt8(b / n) }
                }
            }
        }
    }
    private static var mosaicCache: MosaicGrid?

    // MARK: 0.43 Blur and Magnifier

    /// A part of the picture (points, top left origin) as its own image, or nil when it is off the picture.
    private static func piece(_ r: CGRect, of base: CGImage, pointSize: CGSize) -> (CGImage, CGRect)? {
        let sx = CGFloat(base.width) / pointSize.width, sy = CGFloat(base.height) / pointSize.height
        let px = CGRect(x: r.minX * sx, y: r.minY * sy, width: r.width * sx, height: r.height * sy).integral
            .intersection(CGRect(x: 0, y: 0, width: base.width, height: base.height))
        guard px.width >= 1, px.height >= 1, let img = base.cropping(to: px) else { return nil }
        return (img, CGRect(x: px.minX / sx, y: px.minY / sy, width: px.width / sx, height: px.height / sy))
    }
    private static func put(_ img: CGImage, in r: CGRect) {
        NSImage(cgImage: img, size: r.size).draw(in: r, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue])
    }
    private static let ci = CIContext(options: [.cacheIntermediates: false])
    /// Blurred pieces, kept per picture (held, so a new picture can never get an old picture's blur) and per spot.
    private static var blurBase: CGImage?
    private static var blurCache: [String: (image: CGImage, rect: CGRect)] = [:]
    /// A strong soft blur over `r`: the picture under it, blurred so words cannot be read.
    private static func drawBlur(_ r: CGRect, base: CGImage, pointSize: CGSize) {
        if blurBase !== base { blurBase = base; blurCache = [:] }
        let key = "\(r.integral)"
        if blurCache[key] == nil {
            guard let (img, got) = piece(r, of: base, pointSize: pointSize) else { return }
            if blurCache.count > 24 { blurCache = [:] }
            let radius = HideStyle.blurRadius(pictureWidth: base.width, spotHeight: img.height)
            let input = CIImage(cgImage: img)
            let out = input.clampedToExtent().applyingGaussianBlur(sigma: radius).cropped(to: input.extent)
            guard let cg = ci.createCGImage(out, from: input.extent) else { return }
            blurCache[key] = (cg, got)
        }
        if let b = blurCache[key] { put(b.image, in: b.rect) }
    }
    /// A round lens over `r` showing the spot under its middle twice as big, with a ring in the mark's colour.
    /// 0.44: with `spot`, it shows that spot instead, and a thin line with a small dot runs from the ring to it.
    /// Hide marks are drawn again inside the lens, made bigger the same way, so a lens never shows what was hidden.
    /// 0.44: set while a cropped picture is made: the lens takes nothing from outside it.
    private static var lensLimit: CGRect?
    static func drawLens(_ r: CGRect, spot: CGPoint? = nil, colour: NSColor, base: CGImage?, pointSize: CGSize, hides: [Mark] = []) {
        let d = min(r.width, r.height)
        let lens = CGRect(x: r.midX - d / 2, y: r.midY - d / 2, width: d, height: d)
        let ring = NSBezierPath(ovalIn: lens)
        let ringWidth = max(3, d / 40)
        if let t = spot, let a = Mark.lensLineStart(r, toward: t) {
            // The line under the lens, white-edged like the ring so it shows on dark and light pictures.
            let w = max(1.5, ringWidth / 2), dot = w * 2.2
            let l = NSBezierPath(); l.lineCapStyle = .round; l.move(to: a); l.line(to: t)
            let o = NSBezierPath(ovalIn: CGRect(x: t.x - dot, y: t.y - dot, width: dot * 2, height: dot * 2))
            NSColor.white.withAlphaComponent(0.9).setStroke(); l.lineWidth = w + 2; l.stroke(); o.lineWidth = 2; o.stroke()
            colour.setStroke(); l.lineWidth = w; l.stroke(); colour.setFill(); o.fill()
        }
        if let base, pointSize.width > 0 {
            let z = CGFloat(FocusKind.zoom), s = d / z
            let c = spot ?? CGPoint(x: lens.midX, y: lens.midY)
            var src = CGRect(x: c.x - s / 2, y: c.y - s / 2, width: s, height: s)
            src.origin.x = min(max(0, src.minX), pointSize.width - s); src.origin.y = min(max(0, src.minY), pointSize.height - s)
            // 0.44: a saved or copied crop never shows, in a lens, what the crop cut away.
            if let lim = lensLimit, !lim.contains(src) {
                // Part of the spot was cut away: that part of the lens is plain grey, and nothing from it is drawn.
                NSGraphicsContext.saveGraphicsState(); ring.addClip()
                NSColor(white: 0.85, alpha: 1).setFill(); lens.fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            if let (img, got) = piece(lensLimit.map { src.intersection($0) } ?? src, of: base, pointSize: pointSize) {
                NSGraphicsContext.saveGraphicsState()
                ring.addClip()
                if let lim = lensLimit {
                    let k = src.intersection(lim)
                    NSBezierPath(rect: CGRect(x: lens.minX + (k.minX - src.minX) * z, y: lens.minY + (k.minY - src.minY) * z, width: k.width * z, height: k.height * z)).addClip()
                }
                put(img, in: CGRect(x: lens.minX + (got.minX - src.minX) * z, y: lens.minY + (got.minY - src.minY) * z, width: got.width * z, height: got.height * z))
                let near = hides.filter { m in
                    // A turned mark can reach further than its unturned frame: test a square round it as wide as its diagonal.
                    let f = m.frame, g = m.angle == 0 ? f : { let d = hypot(f.width, f.height); return CGRect(x: f.midX - d / 2, y: f.midY - d / 2, width: d, height: d) }()
                    return g.intersects(src.insetBy(dx: -2, dy: -2))
                }
                if !near.isEmpty {
                    let t = NSAffineTransform()
                    t.translateX(by: lens.minX - src.minX * z, yBy: lens.minY - src.minY * z); t.scale(by: z)
                    t.concat()
                    draw(near, base: base, pointSize: pointSize)
                }
                NSGraphicsContext.restoreGraphicsState()
            }
        }
        ring.lineWidth = ringWidth
        NSColor.white.withAlphaComponent(0.9).setStroke(); ring.lineWidth += 2; ring.stroke()
        ring.lineWidth -= 2; colour.setStroke(); ring.stroke()
    }

    /// Draws the blocks over `r` (points): the picture's pixel grid is cut into squares, each one a single colour.
    private static func drawMosaic(_ r: CGRect, base: CGImage, pointSize: CGSize) {
        if mosaicCache?.image !== base { mosaicCache = MosaicGrid(base) }
        guard let g = mosaicCache else { return }
        let sx = CGFloat(base.width) / pointSize.width, sy = CGFloat(base.height) / pointSize.height
        // The mark's rectangle in whole picture pixels.
        let px0 = Int((r.minX * sx).rounded()), py0 = Int((r.minY * sy).rounded())
        let px1 = Int((r.maxX * sx).rounded()), py1 = Int((r.maxY * sy).rounded())
        guard let cells = HideRule.cells(x: px0, y: py0, width: px1 - px0, height: py1 - py0, block: g.block,
                                         pictureWidth: base.width, pictureHeight: base.height) else { return }
        let gc = NSGraphicsContext.current
        let was = gc?.shouldAntialias ?? true
        gc?.shouldAntialias = false
        for cy in cells.rows {
            for cx in cells.cols {
                let o = (cy * g.cols + cx) * 3
                NSColor(srgbRed: CGFloat(g.rgb[o]) / 255, green: CGFloat(g.rgb[o + 1]) / 255, blue: CGFloat(g.rgb[o + 2]) / 255, alpha: 1).setFill()
                let cx0 = max(px0, cx * g.block), cx1 = min(px1, (cx + 1) * g.block, base.width)
                let cy0 = max(py0, cy * g.block), cy1 = min(py1, (cy + 1) * g.block, base.height)
                NSRect(x: CGFloat(cx0) / sx, y: CGFloat(cy0) / sy, width: CGFloat(cx1 - cx0) / sx, height: CGFloat(cy1 - cy0) / sy).fill()
            }
        }
        gc?.shouldAntialias = was
    }

    /// The captured picture plus the marks as one picture, as sharp as the screen was.
    /// `crop` (points) cuts the picture down; `border` puts a thin edge and a soft shadow round it.
    static func flatten(base: CGImage, pointSize: CGSize, marks: [Mark], crop: CGRect? = nil, border: Bool = false) -> CGImage? {
        let full = CGRect(origin: .zero, size: pointSize)
        let cropPt = crop.map { $0.intersection(full) } ?? full
        let px = CropRule.pixelRect((Double(cropPt.minX), Double(cropPt.minY), Double(cropPt.width), Double(cropPt.height)),
                                    pointSize: (Double(pointSize.width), Double(pointSize.height)), pixelSize: (base.width, base.height))
        let sx = CGFloat(base.width) / pointSize.width, sy = CGFloat(base.height) / pointSize.height
        let space = base.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        let ctx = CGContext(data: nil, width: px.width, height: px.height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info)
            ?? CGContext(data: nil, width: px.width, height: px.height, bitsPerComponent: 8, bytesPerRow: 0,
                         space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info)
        guard let ctx else { return nil }
        // The picture, shifted so the crop's top left sits at the corner.
        ctx.draw(base, in: CGRect(x: -px.x, y: -(base.height - px.y - px.height), width: base.width, height: base.height))
        ctx.translateBy(x: 0, y: CGFloat(px.height))
        ctx.scaleBy(x: sx, y: -sy)
        ctx.translateBy(x: -CGFloat(px.x) / sx, y: -CGFloat(px.y) / sy)
        ctx.setShouldAntialias(true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        lensLimit = crop == nil ? nil : cropPt
        draw(marks, base: base, pointSize: pointSize)
        lensLimit = nil
        NSGraphicsContext.restoreGraphicsState()
        guard let out = ctx.makeImage() else { return nil }
        return border ? withBorderAndShadow(out, scale: sx) : out
    }

    /// A hairline and a soft shadow round the picture, on a see-through margin.
    static func withBorderAndShadow(_ image: CGImage, scale: CGFloat) -> CGImage? {
        let m = Int((18 * scale).rounded())
        let w = image.width + m * 2, h = image.height + m * 2
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        let rect = CGRect(x: m, y: m, width: image.width, height: image.height)
        ctx.setShadow(offset: CGSize(width: 0, height: -3 * scale), blur: 10 * scale, color: NSColor.black.withAlphaComponent(0.35).cgColor)
        ctx.draw(image, in: rect)
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setStrokeColor(NSColor.black.withAlphaComponent(0.25).cgColor)
        ctx.setLineWidth(max(1, scale * 0.5))
        ctx.stroke(rect.insetBy(dx: 0.25, dy: 0.25))
        return ctx.makeImage()
    }

    static func pngData(_ image: CGImage) -> Data? {
        NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }
}

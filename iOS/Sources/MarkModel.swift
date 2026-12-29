import SwiftUI
import UIKit
import HandOverCore

// The Mark screen's data and drawing. Positions are 0...1 of the picture, so the same marks draw on the screen and on the full-size picture.

enum MarkTool: String, CaseIterable, Identifiable {
    case select, arrow, rectangle, line, pen, text, counter, crop, hide
    var id: String { rawValue }
    var title: String {
        switch self {
        case .select: "Select"; case .arrow: "Arrow"; case .rectangle: "Box"; case .line: "Line"; case .pen: "Pen"
        case .text: "Text"; case .counter: "Number"; case .crop: "Crop"; case .hide: "Hide"
        }
    }
    var symbol: String {
        switch self {
        case .select: "cursorarrow"; case .arrow: "arrow.up.right"; case .rectangle: "rectangle"; case .line: "line.diagonal"; case .pen: "pencil.tip"
        case .text: "textformat"; case .counter: "1.circle"; case .crop: "crop"; case .hide: "eye.slash"
        }
    }
    /// The letter on a hardware keyboard (the same as on the Mac).
    var key: String {
        switch self {
        case .select: "V"; case .arrow: "A"; case .rectangle: "R"; case .line: "L"; case .pen: "P"
        case .text: "T"; case .counter: "N"; case .crop: "C"; case .hide: "B"
        }
    }
    var hint: String {
        switch self {
        case .select: "Tap a mark to select it. Drag to move it; drag a round handle to change it."
        case .arrow: "Drag from the tail to the point. Tap an arrow to bend or move it."
        case .rectangle: "Drag from one corner to the opposite corner."
        case .line: "Drag to draw a straight line."
        case .pen: ""
        case .text: "Tap where the words go, then type."
        case .counter: "Tap to place 1, then 2, then 3."
        case .crop: "Drag a corner or an edge of the frame. Drag inside it to move it."
        case .hide: "Drag over what should not be readable."
        }
    }
    /// Each tool has its own colour to begin with.
    var defaultColour: Int {
        switch self {
        case .select: 6; case .arrow: 0; case .rectangle: 1; case .line: 4; case .pen: 5; case .text: 6; case .counter: 3; case .crop: 6; case .hide: 7
        }
    }
}

enum MarkPalette {
    static let colours: [Color] = [
        Color(red: 0.90, green: 0.16, blue: 0.14),   // red
        Color(red: 0.98, green: 0.53, blue: 0.0),    // orange
        Color(red: 1.0, green: 0.80, blue: 0.0),     // yellow
        Color(red: 0.10, green: 0.62, blue: 0.25),   // green
        Color(red: 0.0, green: 0.42, blue: 0.95),    // blue
        Color(red: 0.58, green: 0.25, blue: 0.85),   // purple
        Color(red: 0.10, green: 0.10, blue: 0.12),   // black
    ]
    static let names = ["Red", "Orange", "Yellow", "Green", "Blue", "Purple", "Black"]
    /// Text on top of a colour: dark on yellow, white on the rest.
    static func ink(on index: Int) -> Color { index == 2 ? Color.black : Color.white }
    /// The colour for buttons and labels: black becomes the text colour, so it shows by night too.
    static func chrome(_ index: Int) -> Color { index == 7 ? Palette.brown : index == 6 ? Color(uiColor: .label) : colours[index] }
    /// Text on a selected tool button.
    static func onChrome(_ index: Int) -> Color { index == 7 ? .white : index == 6 ? Color(uiColor: .systemBackground) : (index == 2 ? .black : .white) }
    static let thickness: [CGFloat] = [0.0045, 0.008, 0.0135]       // of the picture width
    /// Text sizes by saved number: 0 S, 1 M, 2 L, and since 0.37 the smaller 3 XS and 4 XXS (added at the end so
    /// saved marks keep their size). On screen they are shown smallest first: `textOrder`.
    static let textSize: [CGFloat] = [0.034, 0.048, 0.065, 0.025, 0.018]
    static let textOrder: [(index: Int, name: String)] = [(4, "XXS"), (3, "XS"), (0, "S"), (1, "M"), (2, "L")]
    /// The size factor for a saved number; an unknown number counts as M.
    static func textFactor(_ i: Int) -> CGFloat { textSize.indices.contains(i) ? textSize[i] : textSize[1] }
    static let counterSize: [CGFloat] = [0.050, 0.068, 0.090]
}

struct MarkItem: Identifiable, Equatable {
    var id = UUID()
    var tool: MarkTool
    var colour: Int
    var thickness: Int
    var a: CGPoint = .zero
    var b: CGPoint = .zero
    var points: [CGPoint] = []
    var text: String = ""
    /// Arrows only: how far the middle of the curve is pushed sideways, in chord lengths (0 = straight).
    var bend: CGFloat = 0.3
    /// Box: see-through fill and rounded corners.
    var filled: Bool = false
    var rounded: Bool = false
    /// Line: dashed, and what the ends look like (0 plain, 1 dot, 2 bar).
    var dashed: Bool = false
    var cap: Int = 0
    /// Text: coloured background (text in the contrast colour), bold, and size (0 S, 1 M, 2 L).
    var box: Bool = false
    var bold: Bool = true
    var textSize: Int = 1
    /// Text, 0.51: a free size set by dragging a corner (share of the picture's width); nil = the picked size S, M, L.
    var textScale: CGFloat? = nil

    /// The same mark moved by `d` (0...1 picture units).
    func translated(by d: CGPoint) -> MarkItem {
        var m = self
        func mv(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + d.x, y: p.y + d.y) }
        m.a = mv(a); m.b = mv(b); m.points = points.map(mv)
        return m
    }
}

struct MarkState: Equatable {
    var items: [MarkItem] = []
    /// The part of the picture to keep, 0...1; nil keeps all.
    var crop: CGRect?
    /// 0.52: words that travel with the picture in a band under it, not on it; empty = none.
    var note: String = ""
    var isEmpty: Bool { items.isEmpty && crop == nil && note.isEmpty }
}

/// Curved arrows, the same rules as the Mac (all in picture pixels).
enum ArrowGeometry {
    /// The control point: the middle of the chord, pushed sideways by `bend` chord lengths.
    static func control(_ a: CGPoint, _ b: CGPoint, _ k: CGFloat) -> CGPoint {
        CGPoint(x: (a.x + b.x) / 2 - k * (b.y - a.y), y: (a.y + b.y) / 2 + k * (b.x - a.x))
    }
    /// The curve as a polyline (for tapping on it).
    static func points(_ a: CGPoint, _ b: CGPoint, _ k: CGFloat) -> [CGPoint] {
        let c = control(a, b, k)
        return (0...24).map { i in
            let t = CGFloat(i) / 24, u = 1 - t
            return CGPoint(x: u * u * a.x + 2 * u * t * c.x + t * t * b.x, y: u * u * a.y + 2 * u * t * c.y + t * t * b.y)
        }
    }
    /// Where the handle in the middle of the curve sits.
    static func middle(_ a: CGPoint, _ b: CGPoint, _ k: CGFloat) -> CGPoint {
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
    static func segmentDistance(_ p: CGPoint, _ s: CGPoint, _ e: CGPoint) -> CGFloat {
        let dx = e.x - s.x, dy = e.y - s.y
        let l2 = dx * dx + dy * dy
        let t = l2 < 0.0001 ? 0 : min(1, max(0, ((p.x - s.x) * dx + (p.y - s.y) * dy) / l2))
        return hypot(p.x - (s.x + t * dx), p.y - (s.y + t * dy))
    }
    /// Distance from `p` to the nearest part of the curve.
    static func distance(from p: CGPoint, a: CGPoint, b: CGPoint, bend k: CGFloat) -> CGFloat {
        let pts = points(a, b, k)
        var best = CGFloat.greatestFiniteMagnitude
        for i in 1..<pts.count {
            let s = pts[i - 1], e = pts[i]
            let dx = e.x - s.x, dy = e.y - s.y
            let l2 = dx * dx + dy * dy
            let t = l2 < 0.0001 ? 0 : min(1, max(0, ((p.x - s.x) * dx + (p.y - s.y) * dy) / l2))
            best = min(best, hypot(p.x - (s.x + t * dx), p.y - (s.y + t * dy)))
        }
        return best
    }
}

enum MarkDrawing {
    /// Pen smoothing: three passes of a moving average that keeps the ends.
    static func smooth(_ pts: [CGPoint]) -> [CGPoint] {
        guard pts.count > 3 else { return pts }
        var p = pts
        for _ in 0..<3 {
            var n = p
            for i in 1..<(p.count - 1) {
                n[i] = CGPoint(x: (p[i - 1].x + p[i].x * 2 + p[i + 1].x) / 4, y: (p[i - 1].y + p[i].y * 2 + p[i + 1].y) / 4)
            }
            p = n
        }
        return p
    }

    /// The text's size as a share of the picture's width: the dragged size, else the picked one.
    static func textFactor(_ it: MarkItem) -> CGFloat { it.textScale ?? MarkPalette.textFactor(it.textSize) }
    static func textFont(_ it: MarkItem, width: CGFloat) -> UIFont {
        .systemFont(ofSize: textFactor(it) * width, weight: it.bold ? .bold : .regular)
    }
    static func textPad(_ it: MarkItem, width: CGFloat) -> CGFloat { it.box ? textFactor(it) * width * 0.3 : 0 }

    /// The mark's outline in picture-size coordinates (`size` is the picture as drawn).
    static func frame(of it: MarkItem, size: CGSize) -> CGRect {
        func pt(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * size.width, y: p.y * size.height) }
        func box(_ pts: [CGPoint]) -> CGRect {
            guard let f = pts.first else { return .zero }
            var x0 = f.x, x1 = f.x, y0 = f.y, y1 = f.y
            for p in pts { x0 = min(x0, p.x); x1 = max(x1, p.x); y0 = min(y0, p.y); y1 = max(y1, p.y) }
            return CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
        }
        switch it.tool {
        case .arrow: return box(ArrowGeometry.points(pt(it.a), pt(it.b), it.bend))
        case .line, .rectangle, .hide: return box([pt(it.a), pt(it.b)])
        case .pen: return box(it.points.map(pt))
        case .text:
            let r = (it.text as NSString).boundingRect(with: CGSize(width: size.width * 0.9, height: size.height), options: [.usesLineFragmentOrigin], attributes: [.font: textFont(it, width: size.width)], context: nil)
            let pad = textPad(it, width: size.width)
            return CGRect(origin: pt(it.a), size: CGSize(width: ceil(r.width) + pad * 2, height: ceil(r.height) + pad * 1.2))
        case .counter:
            let d = MarkPalette.counterSize[it.thickness] * size.width
            let c = pt(it.a)
            return CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d)
        case .select, .crop: return .zero
        }
    }

    static func label(index: Int, start: Int, letters: Bool) -> String {
        let n = start + index
        if !letters { return "\(n)" }
        let scalars = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        let i = max(0, n - 1)
        let round = i / 26
        return String(scalars[i % 26]) + (round == 0 ? "" : "\(round + 1)")
    }

    static func draw(_ ctx: inout GraphicsContext, items: [MarkItem], size: CGSize, start: Int, letters: Bool, mosaic: MosaicGrid? = nil) {
        var counter = 0
        for it in items {
            let col = MarkPalette.colours[min(it.colour, MarkPalette.colours.count - 1)]
            let w = max(1.5, MarkPalette.thickness[it.thickness] * size.width)
            let a = CGPoint(x: it.a.x * size.width, y: it.a.y * size.height)
            let b = CGPoint(x: it.b.x * size.width, y: it.b.y * size.height)
            switch it.tool {
            case .line:
                var p = Path(); p.move(to: a); p.addLine(to: b)
                ctx.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: it.dashed ? .butt : .round, dash: it.dashed ? [w * 2.2, w * 1.8] : []))
                if it.cap != 0 {
                    for (e, o) in [(b, a), (a, b)] {
                        if it.cap == 1 {
                            let r = w * 1.5
                            ctx.fill(Path(ellipseIn: CGRect(x: e.x - r, y: e.y - r, width: r * 2, height: r * 2)), with: .color(col))
                        } else {
                            let dx = e.x - o.x, dy = e.y - o.y, len = hypot(dx, dy)
                            guard len > 0 else { continue }
                            let nx = -dy / len * w * 2, ny = dx / len * w * 2
                            var bar = Path(); bar.move(to: CGPoint(x: e.x + nx, y: e.y + ny)); bar.addLine(to: CGPoint(x: e.x - nx, y: e.y - ny))
                            ctx.stroke(bar, with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round))
                        }
                    }
                }
            case .arrow:
                let c = ArrowGeometry.control(a, b, it.bend)
                // The head points along the end of the curve (from the control point to the tip).
                let chord = max(1, hypot(b.x - a.x, b.y - a.y))
                let from = (abs(it.bend) < 0.0001 || hypot(c.x - b.x, c.y - b.y) < 1) ? a : c
                let dx = b.x - from.x, dy = b.y - from.y
                let len = max(1, hypot(dx, dy))
                let ux = dx / len, uy = dy / len
                let head = min(chord * 0.6, max(w * 4.5, size.width * 0.035))
                let base = CGPoint(x: b.x - ux * head * 0.8, y: b.y - uy * head * 0.8)
                // The shaft is the same curve, ending at the middle of the head so the tip stays sharp.
                var shaft = Path(); shaft.move(to: a)
                shaft.addCurve(to: base,
                               control1: CGPoint(x: a.x + (c.x - a.x) * 2 / 3, y: a.y + (c.y - a.y) * 2 / 3),
                               control2: CGPoint(x: base.x + (c.x - base.x) * 2 / 3, y: base.y + (c.y - base.y) * 2 / 3))
                ctx.stroke(shaft, with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round))
                let nx = -uy, ny = ux
                var tri = Path()
                tri.move(to: b)
                tri.addLine(to: CGPoint(x: b.x - ux * head + nx * head * 0.42, y: b.y - uy * head + ny * head * 0.42))
                tri.addLine(to: CGPoint(x: b.x - ux * head - nx * head * 0.42, y: b.y - uy * head - ny * head * 0.42))
                tri.closeSubpath()
                ctx.fill(tri, with: .color(col))
            case .rectangle:
                let r = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
                let radius: CGFloat = it.rounded ? min(size.width * 0.03, min(r.width, r.height) / 4 + size.width * 0.012) : 0
                let path = Path(roundedRect: r, cornerRadius: radius)
                if it.filled { ctx.fill(path, with: .color(col.opacity(0.25))) }
                ctx.stroke(path, with: .color(col), style: StrokeStyle(lineWidth: w, lineJoin: .round))
            case .pen:
                let pts = it.points.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
                guard let first = pts.first else { break }
                var p = Path()
                p.move(to: first)
                if pts.count == 1 { p.addLine(to: first) }
                else if pts.count == 2 { p.addLine(to: pts[1]) }
                else {
                    for i in 1..<(pts.count - 1) {
                        let mid = CGPoint(x: (pts[i].x + pts[i + 1].x) / 2, y: (pts[i].y + pts[i + 1].y) / 2)
                        p.addQuadCurve(to: mid, control: pts[i])
                    }
                    p.addLine(to: pts[pts.count - 1])
                }
                ctx.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
            case .text:
                guard !it.text.isEmpty else { break }
                let fs = textFactor(it) * size.width
                let ink = it.box ? MarkPalette.ink(on: it.colour) : col
                let t = ctx.resolve(Text(it.text).font(.system(size: fs, weight: it.bold ? .bold : .regular)).foregroundColor(ink))
                let m = t.measure(in: CGSize(width: size.width * 0.9, height: size.height))
                let pad = it.box ? fs * 0.3 : 0
                if it.box {
                    let boxRect = CGRect(x: a.x, y: a.y, width: m.width + pad * 2, height: m.height + pad * 1.2)
                    ctx.fill(Path(roundedRect: boxRect, cornerRadius: fs * 0.3), with: .color(col))
                }
                ctx.draw(t, at: CGPoint(x: a.x + pad, y: a.y + pad * 0.6), anchor: .topLeading)
            case .counter:
                let d = MarkPalette.counterSize[it.thickness] * size.width
                let circle = CGRect(x: a.x - d / 2, y: a.y - d / 2, width: d, height: d)
                ctx.fill(Path(ellipseIn: circle), with: .color(col))
                ctx.stroke(Path(ellipseIn: circle), with: .color(.white), style: StrokeStyle(lineWidth: max(1.5, d * 0.07)))
                let t = ctx.resolve(Text(label(index: counter, start: start, letters: letters)).font(.system(size: d * 0.56, weight: .bold)).foregroundColor(MarkPalette.ink(on: it.colour)))
                ctx.draw(t, at: a, anchor: .center)
                counter += 1
            case .hide:
                guard let g = mosaic else { break }
                let r = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
                g.draw(&ctx, in: r, canvas: size)
            case .crop, .select:
                break
            }
        }
    }
}

/// The picture as coarse blocks: one average colour per block, blocks on the picture's own pixel grid.
struct MosaicGrid {
    let block: Int
    let cols: Int, rows: Int
    /// Picture size in pixels.
    let pixels: CGSize
    private let rgb: [UInt8]

    init?(_ image: UIImage) {
        guard let cg = image.cgImage else { return nil }
        let w = cg.width, h = cg.height
        guard w > 0, h > 0 else { return nil }
        let blk = HideBlocks.blockSize(width: w, height: h)
        let nc = (w + blk - 1) / blk, nr = (h + blk - 1) / blk
        var data = [UInt8](repeating: 0, count: nc * nr * 4)
        let ok: Bool = data.withUnsafeMutableBytes { buf in
            guard let c = CGContext(data: buf.baseAddress, width: nc, height: nr, bitsPerComponent: 8, bytesPerRow: nc * 4,
                                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            c.setFillColor(UIColor.white.cgColor); c.fill(CGRect(x: 0, y: 0, width: nc, height: nr))
            c.interpolationQuality = .high
            // One block = one pixel here; the picture's top row sits at the top of the buffer.
            let bw = CGFloat(w) / CGFloat(blk), bh = CGFloat(h) / CGFloat(blk)
            c.draw(cg, in: CGRect(x: 0, y: CGFloat(nr) - bh, width: bw, height: bh))
            return true
        }
        block = blk; cols = nc; rows = nr; pixels = CGSize(width: w, height: h)
        guard ok else { return nil }
        rgb = data
    }

    /// Fills the blocks that fall inside `rect` (canvas coordinates; `canvas` is the size the picture is drawn at).
    func draw(_ ctx: inout GraphicsContext, in rect: CGRect, canvas: CGSize) {
        guard rect.width > 0, rect.height > 0, canvas.width > 0, canvas.height > 0 else { return }
        let sx = canvas.width / pixels.width, sy = canvas.height / pixels.height
        let bw = CGFloat(block) * sx, bh = CGFloat(block) * sy
        let c0 = max(0, Int(floor(rect.minX / bw))), c1 = min(cols - 1, Int(floor((rect.maxX - 0.001) / bw)))
        let r0 = max(0, Int(floor(rect.minY / bh))), r1 = min(rows - 1, Int(floor((rect.maxY - 0.001) / bh)))
        guard c0 <= c1, r0 <= r1 else { return }
        for r in r0...r1 {
            for c in c0...c1 {
                let cell = CGRect(x: CGFloat(c) * bw, y: CGFloat(r) * bh, width: bw, height: bh)
                // A little overlap so no hairlines show between blocks at odd zoom levels.
                let clipped = cell.insetBy(dx: -0.4, dy: -0.4).intersection(rect)
                guard !clipped.isNull, clipped.width > 0, clipped.height > 0 else { continue }
                let i = (r * cols + c) * 4
                ctx.fill(Path(clipped), with: .color(Color(.sRGB, red: Double(rgb[i]) / 255, green: Double(rgb[i + 1]) / 255, blue: Double(rgb[i + 2]) / 255, opacity: 1)))
            }
        }
    }
}

/// The picture with its marks, drawn the same on screen and at full size.
struct MarkedPicture: View {
    let image: UIImage
    let items: [MarkItem]
    let start: Int
    let letters: Bool
    var mosaic: MosaicGrid? = nil
    var body: some View {
        GeometryReader { g in
            ZStack {
                Image(uiImage: image).resizable().frame(width: g.size.width, height: g.size.height)
                Canvas { ctx, size in
                    MarkDrawing.draw(&ctx, items: items, size: size, start: start, letters: letters, mosaic: mosaic)
                }
                .frame(width: g.size.width, height: g.size.height)
            }
        }
    }
}

extension UIImage {
    /// Upright, one pixel per point.
    func normalised() -> UIImage {
        let px = CGSize(width: size.width * scale, height: size.height * scale)
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
        return UIGraphicsImageRenderer(size: px, format: f).image { _ in draw(in: CGRect(origin: .zero, size: px)) }
    }
}

extension Notification.Name { static let deviceShaken = Notification.Name("handover.deviceShaken") }

extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        if motion == .motionShake { NotificationCenter.default.post(name: .deviceShaken, object: nil) }
    }
}

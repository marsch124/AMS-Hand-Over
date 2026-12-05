import SwiftUI
import UIKit

// The Mark screen's data and drawing. Positions are 0...1 of the picture, so the same marks draw on the screen and on the full-size picture.

enum MarkTool: String, CaseIterable, Identifiable {
    case arrow, rectangle, line, pen, text, counter, crop
    var id: String { rawValue }
    var title: String {
        switch self {
        case .arrow: "Arrow"; case .rectangle: "Box"; case .line: "Line"; case .pen: "Pen"
        case .text: "Text"; case .counter: "Number"; case .crop: "Crop"
        }
    }
    var symbol: String {
        switch self {
        case .arrow: "arrow.up.right"; case .rectangle: "rectangle"; case .line: "line.diagonal"; case .pen: "pencil.tip"
        case .text: "textformat"; case .counter: "1.circle"; case .crop: "crop"
        }
    }
    var hint: String {
        switch self {
        case .arrow: "Drag from the tail to the point of the arrow."
        case .rectangle: "Drag from one corner to the opposite corner."
        case .line: "Drag to draw a straight line."
        case .pen: "Draw freely; the line is smoothed."
        case .text: "Tap where the text goes, then type."
        case .counter: "Tap to place 1, then 2, then 3."
        case .crop: "Drag over the part of the picture to keep."
        }
    }
    /// Each tool has its own colour to begin with.
    var defaultColour: Int {
        switch self {
        case .arrow: 0; case .rectangle: 1; case .line: 4; case .pen: 5; case .text: 6; case .counter: 3; case .crop: 6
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
    static let thickness: [CGFloat] = [0.0045, 0.008, 0.0135]       // of the picture width
    static let textSize: [CGFloat] = [0.034, 0.048, 0.065]
    static let counterSize: [CGFloat] = [0.050, 0.068, 0.090]
}

struct MarkItem: Identifiable, Equatable {
    let id = UUID()
    var tool: MarkTool
    var colour: Int
    var thickness: Int
    var a: CGPoint = .zero
    var b: CGPoint = .zero
    var points: [CGPoint] = []
    var text: String = ""
}

struct MarkState: Equatable {
    var items: [MarkItem] = []
    /// The part of the picture to keep, 0...1; nil keeps all.
    var crop: CGRect?
    var isEmpty: Bool { items.isEmpty && crop == nil }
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

    static func label(index: Int, start: Int, letters: Bool) -> String {
        let n = start + index
        if !letters { return "\(n)" }
        let scalars = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        let i = max(0, n - 1)
        let round = i / 26
        return String(scalars[i % 26]) + (round == 0 ? "" : "\(round + 1)")
    }

    static func draw(_ ctx: inout GraphicsContext, items: [MarkItem], size: CGSize, start: Int, letters: Bool) {
        var counter = 0
        for it in items {
            let col = MarkPalette.colours[it.colour]
            let w = max(1.5, MarkPalette.thickness[it.thickness] * size.width)
            let a = CGPoint(x: it.a.x * size.width, y: it.a.y * size.height)
            let b = CGPoint(x: it.b.x * size.width, y: it.b.y * size.height)
            switch it.tool {
            case .line:
                var p = Path(); p.move(to: a); p.addLine(to: b)
                ctx.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round))
            case .arrow:
                let dx = b.x - a.x, dy = b.y - a.y
                let len = max(1, hypot(dx, dy))
                let ux = dx / len, uy = dy / len
                let head = min(len * 0.6, max(w * 4.5, size.width * 0.035))
                let base = CGPoint(x: b.x - ux * head * 0.8, y: b.y - uy * head * 0.8)
                var shaft = Path(); shaft.move(to: a); shaft.addLine(to: base)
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
                ctx.stroke(Path(roundedRect: r, cornerRadius: w * 1.2), with: .color(col), style: StrokeStyle(lineWidth: w, lineJoin: .round))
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
                let fs = MarkPalette.textSize[it.thickness] * size.width
                let t = ctx.resolve(Text(it.text).font(.system(size: fs, weight: .bold)).foregroundColor(MarkPalette.ink(on: it.colour)))
                let m = t.measure(in: CGSize(width: size.width * 0.9, height: size.height))
                let pad = fs * 0.35
                let box = CGRect(x: a.x, y: a.y, width: m.width + pad * 2, height: m.height + pad * 1.2)
                ctx.fill(Path(roundedRect: box, cornerRadius: fs * 0.3), with: .color(col))
                ctx.draw(t, at: CGPoint(x: box.minX + pad, y: box.minY + pad * 0.6), anchor: .topLeading)
            case .counter:
                let d = MarkPalette.counterSize[it.thickness] * size.width
                let circle = CGRect(x: a.x - d / 2, y: a.y - d / 2, width: d, height: d)
                ctx.fill(Path(ellipseIn: circle), with: .color(col))
                ctx.stroke(Path(ellipseIn: circle), with: .color(.white), style: StrokeStyle(lineWidth: max(1.5, d * 0.07)))
                let t = ctx.resolve(Text(label(index: counter, start: start, letters: letters)).font(.system(size: d * 0.56, weight: .bold)).foregroundColor(MarkPalette.ink(on: it.colour)))
                ctx.draw(t, at: a, anchor: .center)
                counter += 1
            case .crop:
                break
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
    var body: some View {
        GeometryReader { g in
            ZStack {
                Image(uiImage: image).resizable().frame(width: g.size.width, height: g.size.height)
                Canvas { ctx, size in
                    MarkDrawing.draw(&ctx, items: items, size: size, start: start, letters: letters)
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

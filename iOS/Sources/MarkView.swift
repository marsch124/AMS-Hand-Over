import SwiftUI
import UIKit
import ImageIO
import HandOverCore

/// What the Mark screen hands back.
enum MarkOutcome {
    /// Nothing was marked or cropped: send the original file untouched.
    case original
    /// Marked: the new picture as PNG.
    case marked(Data)
}

struct MarkSource: Identifiable {
    let id = UUID()
    let url: URL
    let name: String
    let kind: ItemKind
}

struct MarkView: View {
    let source: MarkSource
    /// The words on the main button ("Send" in the Share sheet).
    var sendTitle = "Send to Mac"
    /// Share sheet only: the picture on screen is cut down to this many pixels on its longer side (memory); nil = full.
    var displayMaxSide: Int?
    /// Share sheet only: the sent picture is cut down to this many pixels in all; nil = full resolution.
    var exportMaxPixels: Int?
    let done: (MarkOutcome) -> Void
    let cancel: () -> Void

    @State private var image: UIImage?
    @State private var state = MarkState()
    @State private var history: [MarkState] = []
    @State private var tool: MarkTool = .arrow
    @State private var colours: [MarkTool: Int] = Dictionary(uniqueKeysWithValues: MarkTool.allCases.map { ($0, $0.defaultColour) })
    @State private var thickness = 1
    @State private var start = 1
    @State private var letters = false
    @State private var draft: MarkItem?
    @State private var draftCrop: CGRect?
    @State private var dragStart: CGPoint?
    @State private var askText = false
    @State private var typed = ""
    @State private var textAt: CGPoint = .zero
    @State private var failed = false
    @State private var selected: UUID?
    @State private var zoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var mode: DragMode = .draw
    @State private var editBase: MarkState?
    @State private var dragStartPoint: CGPoint = .zero

    private enum DragMode { case draw, endA, endB, bend }

    private var colour: Int { colours[tool] ?? 0 }
    private var selectedIndex: Int? {
        guard let id = selected else { return nil }
        return state.items.firstIndex { $0.id == id && $0.tool == .arrow }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                canvasArea
                controls
            }
            .background(Color(.systemGroupedBackground))
            .toolbar(.hidden, for: .navigationBar)
        }
        .task { load() }
        .onChange(of: tool) { _, _ in selected = nil }
        .onReceive(NotificationCenter.default.publisher(for: .deviceShaken)) { _ in undo() }
        .alert("Text", isPresented: $askText) {
            TextField("Text", text: $typed)
            Button("Add") { addText() }
            Button("Cancel", role: .cancel) { typed = "" }
        } message: { Text("Type the words to put on the picture.") }
        .alert("This picture could not be opened", isPresented: $failed) {
            Button("OK", action: cancel)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack {
            Button("Cancel", action: cancel).buttonStyle(.bordered).tint(.secondary).accessibilityIdentifier("mark.cancel")
            Spacer()
            Button { undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                .buttonStyle(.bordered).tint(Palette.guide)
                .disabled(history.isEmpty)
                .keyboardShortcut("z", modifiers: .command)
                .accessibilityIdentifier("mark.undo")
            Spacer()
            Button { finish() } label: { Label(sendTitle, systemImage: "paperplane.fill") }
                .buttonStyle(.borderedProminent).tint(Palette.send)
                .disabled(image == nil)
                .accessibilityIdentifier("mark.done")
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
    }

    // MARK: Picture

    private struct Geo { var area: CGSize; var fit: CGSize }

    private var canvasArea: some View {
        GeometryReader { g in
            if let image {
                let fit = fitted(image.size, in: g.size)
                let geo = Geo(area: g.size, fit: fit)
                ZStack {
                    ZStack {
                        MarkedPicture(image: image, items: state.items + (draft.map { [$0] } ?? []), start: start, letters: letters)
                        cropOverlay
                    }
                    .frame(width: fit.width, height: fit.height)
                    .scaleEffect(zoom)
                    .offset(pan)
                    handles(geo)
                    MarkTouchLayer(
                        onBegan: { began($0, geo) }, onMoved: { moved($0, geo) }, onEnded: { ended($0, geo) },
                        onCancelled: { cancelDrag() },
                        onPinch: { pinched($0, at: $1, geo) }, onPan: { panned($0, geo) })
                        .accessibilityIdentifier("mark.canvas")
                    if zoom > 1.001 {
                        VStack {
                            HStack {
                                Spacer()
                                Button { fitAll() } label: { Label("Fit", systemImage: "arrow.up.left.and.arrow.down.right") }
                                    .buttonStyle(.borderedProminent).tint(Palette.guide).controlSize(.small)
                                    .accessibilityIdentifier("mark.fit")
                            }
                            Spacer()
                        }
                        .padding(6)
                    }
                }
                .frame(width: g.size.width, height: g.size.height)
                .clipped()
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(6)
    }

    // MARK: Zoom and pan

    private func fitAll() { zoom = 1; pan = .zero }

    private func clampPan(_ geo: Geo) {
        guard zoom > 1.001 else { pan = .zero; return }
        let mx = max(0, geo.fit.width * zoom - geo.area.width) / 2 + geo.area.width * 0.25
        let my = max(0, geo.fit.height * zoom - geo.area.height) / 2 + geo.area.height * 0.25
        pan = CGSize(width: min(mx, max(-mx, pan.width)), height: min(my, max(-my, pan.height)))
    }

    private func pinched(_ scale: CGFloat, at centre: CGPoint, _ geo: Geo) {
        let z = min(8, max(1, zoom * scale))
        guard z != zoom else { return }
        // The point of the picture under the fingers stays under the fingers.
        let c = CGPoint(x: centre.x - geo.area.width / 2, y: centre.y - geo.area.height / 2)
        let k = z / zoom
        pan = CGSize(width: c.x - (c.x - pan.width) * k, height: c.y - (c.y - pan.height) * k)
        zoom = z
        clampPan(geo)
    }

    private func panned(_ d: CGSize, _ geo: Geo) {
        guard zoom > 1.001 else { return }
        pan = CGSize(width: pan.width + d.width, height: pan.height + d.height)
        clampPan(geo)
    }

    /// Picture position 0...1 for a touch on the screen area (not clamped).
    private func toNorm(_ loc: CGPoint, _ geo: Geo) -> CGPoint {
        let lx = (loc.x - geo.area.width / 2 - pan.width) / zoom
        let ly = (loc.y - geo.area.height / 2 - pan.height) / zoom
        return CGPoint(x: (lx + geo.fit.width / 2) / geo.fit.width, y: (ly + geo.fit.height / 2) / geo.fit.height)
    }
    private func toScreen(_ n: CGPoint, _ geo: Geo) -> CGPoint {
        CGPoint(x: (n.x * geo.fit.width - geo.fit.width / 2) * zoom + pan.width + geo.area.width / 2,
                y: (n.y * geo.fit.height - geo.fit.height / 2) * zoom + pan.height + geo.area.height / 2)
    }
    private func clamp(_ p: CGPoint) -> CGPoint { CGPoint(x: min(1, max(0, p.x)), y: min(1, max(0, p.y))) }

    // MARK: Handles of the selected arrow

    @ViewBuilder private func handles(_ geo: Geo) -> some View {
        if let i = selectedIndex {
            let it = state.items[i]
            let a = toScreen(it.a, geo), b = toScreen(it.b, geo)
            let m = ArrowGeometry.middle(a, b, it.bend)
            ZStack {
                Path { p in p.move(to: a); p.addLine(to: b) }
                    .stroke(Color.white.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                ForEach(0..<2, id: \.self) { n in
                    let pt = n == 0 ? a : b
                    Circle().fill(Color.white).frame(width: 14, height: 14)
                        .overlay(Circle().strokeBorder(MarkPalette.colours[it.colour], lineWidth: 3))
                        .shadow(radius: 1.5).position(pt)
                }
                Circle().fill(Palette.waiting).frame(width: 18, height: 18)
                    .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
                    .shadow(radius: 1.5).position(m)
            }
            .allowsHitTesting(false)
            .accessibilityIdentifier("mark.arrow.handles")
        }
    }

    private func fitted(_ s: CGSize, in box: CGSize) -> CGSize {
        guard s.width > 0, s.height > 0 else { return box }
        let k = min(box.width / s.width, box.height / s.height)
        return CGSize(width: s.width * k, height: s.height * k)
    }

    /// The part outside the crop is dimmed; the crop being drawn has a white frame.
    private var cropOverlay: some View {
        GeometryReader { g in
            let r = draftCrop ?? state.crop
            if let r {
                let rect = CGRect(x: r.minX * g.size.width, y: r.minY * g.size.height, width: r.width * g.size.width, height: r.height * g.size.height)
                Path { p in p.addRect(CGRect(origin: .zero, size: g.size)); p.addRect(rect) }
                    .fill(Color.black.opacity(0.5), style: FillStyle(eoFill: true))
                Path { $0.addRect(rect) }.stroke(Color.white, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: One finger

    private func cancelDrag() {
        if let base = editBase { state = base }
        editBase = nil; draft = nil; draftCrop = nil; mode = .draw
    }

    private func began(_ loc: CGPoint, _ geo: Geo) {
        mode = .draw
        editBase = nil
        dragStartPoint = clamp(toNorm(loc, geo))
        if tool == .arrow, let i = selectedIndex {
            let it = state.items[i]
            let a = toScreen(it.a, geo), b = toScreen(it.b, geo), m = ArrowGeometry.middle(a, b, it.bend)
            let hits: [(DragMode, CGFloat)] = [(.bend, hypot(loc.x - m.x, loc.y - m.y)), (.endA, hypot(loc.x - a.x, loc.y - a.y)), (.endB, hypot(loc.x - b.x, loc.y - b.y))]
            if let h = hits.filter({ $0.1 <= 26 }).min(by: { $0.1 < $1.1 }) { mode = h.0; editBase = state }
        }
    }

    private func moved(_ loc: CGPoint, _ geo: Geo) {
        let p = clamp(toNorm(loc, geo))
        let s = dragStartPoint
        if mode != .draw, let i = selectedIndex {
            switch mode {
            case .endA: state.items[i].a = p
            case .endB: state.items[i].b = p
            case .bend:
                let a = toScreen(state.items[i].a, geo), b = toScreen(state.items[i].b, geo)
                state.items[i].bend = ArrowGeometry.bend(a: a, b: b, middleAt: loc)
            case .draw: break
            }
            return
        }
        switch tool {
        case .arrow, .rectangle, .line:
            var it = MarkItem(tool: tool, colour: colour, thickness: thickness); it.a = s; it.b = p
            draft = it
        case .pen:
            if draft == nil { var it = MarkItem(tool: .pen, colour: colour, thickness: thickness); it.points = [s]; draft = it }
            draft?.points.append(p)
        case .text:
            break
        case .counter:
            var it = MarkItem(tool: .counter, colour: colour, thickness: thickness); it.a = p
            draft = it
        case .crop:
            draftCrop = CGRect(x: min(s.x, p.x), y: min(s.y, p.y), width: abs(p.x - s.x), height: abs(p.y - s.y))
        }
    }

    private func ended(_ loc: CGPoint, _ geo: Geo) {
        defer { draft = nil; draftCrop = nil; mode = .draw; editBase = nil }
        if mode != .draw {
            if let base = editBase, base != state { history.append(base) }
            return
        }
        let p = clamp(toNorm(loc, geo))
        let s = dragStartPoint
        // How far the finger travelled, in screen points.
        let sp = toScreen(s, geo), ep = toScreen(p, geo)
        let travelled = hypot(ep.x - sp.x, ep.y - sp.y)
        let size = CGSize(width: geo.fit.width * zoom, height: geo.fit.height * zoom)
        switch tool {
        case .arrow, .rectangle, .line:
            if travelled > 6 {
                var it = MarkItem(tool: tool, colour: colour, thickness: thickness); it.a = s; it.b = p
                add(it)
                selected = tool == .arrow ? it.id : nil
            } else if tool == .arrow {
                selected = arrow(near: loc, geo)
            }
        case .pen:
            if var it = draft { it.points = MarkDrawing.smooth(it.points); add(it) }
        case .counter:
            var it = MarkItem(tool: .counter, colour: colour, thickness: thickness); it.a = p
            add(it)
        case .text:
            textAt = p; typed = ""; askText = true
        case .crop:
            if let r = draftCrop, r.width * size.width > 24, r.height * size.height > 24 { push(); state.crop = r }
        }
    }

    /// The topmost arrow whose curve passes within about a finger's width of the touch.
    private func arrow(near loc: CGPoint, _ geo: Geo) -> UUID? {
        for it in state.items.reversed() where it.tool == .arrow {
            let d = ArrowGeometry.distance(from: loc, a: toScreen(it.a, geo), b: toScreen(it.b, geo), bend: it.bend)
            if d <= 20 { return it.id }
        }
        return nil
    }

    // MARK: Changes and undo

    private func push() { history.append(state) }
    private func add(_ it: MarkItem) { push(); state.items.append(it) }
    private func undo() { if let last = history.popLast() { state = last; if selectedIndex == nil { selected = nil } } }

    private func addText() {
        let t = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        typed = ""
        guard !t.isEmpty else { return }
        var it = MarkItem(tool: .text, colour: colour, thickness: thickness); it.a = textAt; it.text = t
        add(it)
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Text(tool.hint).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                if tool == .arrow, let i = selectedIndex {
                    Button { push(); state.items[i].bend = 0 } label: { Label("Straighten", systemImage: "arrow.up.right") }
                        .buttonStyle(.bordered).tint(Palette.waiting).controlSize(.small)
                        .disabled(abs(state.items[i].bend) < 0.0001)
                        .accessibilityIdentifier("mark.straighten")
                }
            }
            HStack(spacing: 6) {
                if tool == .crop {
                    Button { if state.crop != nil { push(); state.crop = nil } } label: { Label("Reset crop", systemImage: "arrow.counterclockwise") }
                        .buttonStyle(.bordered).tint(MarkPalette.chrome(tool.defaultColour))
                        .disabled(state.crop == nil).accessibilityIdentifier("mark.resetcrop")
                    Spacer()
                } else {
                    ForEach(MarkPalette.colours.indices, id: \.self) { i in
                        Button { colours[tool] = i } label: {
                            Circle().fill(MarkPalette.colours[i]).frame(width: 24, height: 24).overlay(Circle().strokeBorder(Color.secondary.opacity(i == 6 ? 0.8 : 0), lineWidth: 1))
                                .overlay(Circle().strokeBorder(Color.primary, lineWidth: i == colour ? 3 : 0).padding(-3))
                        }
                        .buttonStyle(.plain).padding(2)
                        .accessibilityLabel(MarkPalette.names[i]).accessibilityIdentifier("mark.colour.\(i)")
                    }
                    Spacer(minLength: 4)
                    ForEach(0..<3, id: \.self) { t in
                        Button { thickness = t } label: {
                            Capsule().fill(MarkPalette.chrome(colour)).frame(width: 22, height: CGFloat(3 + t * 3))
                                .frame(width: 34, height: 30)
                                .background(RoundedRectangle(cornerRadius: 7).fill(t == thickness ? Color.secondary.opacity(0.25) : Color.clear))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(["Thin", "Medium", "Thick"][t]).accessibilityIdentifier("mark.thickness.\(t)")
                    }
                }
            }
            if tool == .counter {
                HStack {
                    Text("Start at").font(.subheadline)
                    Menu {
                        ForEach(1...20, id: \.self) { n in Button(letters ? MarkDrawing.label(index: 0, start: n, letters: true) : "\(n)") { start = n } }
                    } label: {
                        Text(MarkDrawing.label(index: 0, start: start, letters: letters)).font(.subheadline.weight(.semibold))
                            .foregroundStyle(MarkPalette.chrome(colour))
                            .padding(.horizontal, 10).padding(.vertical, 3)
                            .background(Capsule().fill(MarkPalette.chrome(colour).opacity(0.25)))
                    }
                    .accessibilityIdentifier("mark.start")
                    Spacer()
                    Toggle("Letters A B C", isOn: $letters).font(.subheadline).fixedSize().tint(Palette.send)
                        .accessibilityIdentifier("mark.letters")
                }
            }
            HStack(spacing: 4) {
                ForEach(MarkTool.allCases) { t in
                    Button { tool = t } label: {
                        VStack(spacing: 1) {
                            Image(systemName: t.symbol).font(.system(size: 19, weight: .medium))
                            Text(t.title).font(.caption2)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 5)
                        .foregroundStyle(t == tool ? MarkPalette.onChrome(colours[t] ?? t.defaultColour) : MarkPalette.chrome(colours[t] ?? t.defaultColour))
                        .background(RoundedRectangle(cornerRadius: 9).fill(t == tool ? MarkPalette.chrome(colours[t] ?? t.defaultColour) : Color.clear))
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("mark.tool.\(t.rawValue)")
                }
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(.bar)
    }

    // MARK: Open and finish

    private func load() {
        guard image == nil else { return }
        if let u = MarkImage.load(source.url, maxSide: displayMaxSide, maxPixels: nil) { image = u } else { failed = true }
    }

    @MainActor private func finish() {
        guard let shown = image else { return }
        if state.isEmpty { done(.original); return }
        // Always the whole picture at full resolution (in the Share sheet, up to its memory budget).
        let image = displayMaxSide == nil ? shown : (MarkImage.load(source.url, maxSide: nil, maxPixels: exportMaxPixels) ?? shown)
        let size = image.size
        let content = MarkedPicture(image: image, items: state.items, start: start, letters: letters).frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 1
        guard var out = renderer.uiImage else { failed = true; return }
        if let c = state.crop, let cg = out.cgImage {
            let rect = CGRect(x: c.minX * size.width, y: c.minY * size.height, width: c.width * size.width, height: c.height * size.height).integral
            if let cropped = cg.cropping(to: rect) { out = UIImage(cgImage: cropped) }
        }
        guard let data = out.pngData() else { failed = true; return }
        done(.marked(data))
    }
}

/// Opening a picture upright, one pixel per point, optionally cut down (long side, or total pixels) without loading it whole.
enum MarkImage {
    static func load(_ url: URL, maxSide: Int?, maxPixels: Int?) -> UIImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int, let h = props[kCGImagePropertyPixelHeight] as? Int else { return nil }
        var side = max(w, h)
        if let m = maxSide { side = min(side, m) }
        if let px = maxPixels, w * h > px { side = min(side, Int(Double(max(w, h)) * (Double(px) / Double(w * h)).squareRoot())) }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: side,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return UIImage(cgImage: cg, scale: 1, orientation: .up)
    }
}

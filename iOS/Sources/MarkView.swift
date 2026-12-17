import SwiftUI
import UIKit
import ImageIO
import HandOverCore
import MessageUI
import GameController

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
    /// Marks to start with (reopened from Recent marks).
    var initial: MarkState? = nil
    /// One marking session; reopening a recent mark keeps its session so history updates in place.
    var session: String = UUID().uuidString
}

struct MarkView: View {
    let source: MarkSource
    /// The words on the main button ("Send" in the Share sheet).
    var sendTitle = "Send to Mac"
    /// Share sheet (0.37): one icon button per place instead of the Send button, e.g. ["iPad", "Mac"].
    /// A tap calls `sendTo` with the place, then finishes the picture like Send.
    var sendTargets: [String] = []
    var sendTo: (String) -> Void = { _ in }
    /// Set by the first tap on a place button, so a quick second tap cannot send this picture twice.
    @State private var sentOnce = false
    /// Share sheet only: the picture on screen is cut down to this many pixels on its longer side (memory); nil = full.
    var displayMaxSide: Int?
    /// Share sheet only: the sent picture is cut down to this many pixels in all; nil = full resolution.
    var exportMaxPixels: Int?
    /// Marks to start with (for example reopened from history), applied once the picture is loaded.
    var initialState: MarkState? = nil
    /// Keep finished pictures in Recent marks (off in the Share sheet).
    var keepsHistory = true
    let done: (MarkOutcome) -> Void
    let cancel: () -> Void

    @State private var image: UIImage?
    @State private var state = MarkState()
    @State private var history: [MarkState] = []
    @State private var future: [MarkState] = []
    /// 0.41: opens with Number picked (was Arrow).
    @State private var tool: MarkTool = .counter
    @State var colours: [MarkTool: Int] = Dictionary(uniqueKeysWithValues: MarkTool.allCases.map { ($0, $0.defaultColour) })
    @State var thickness = 1
    @AppStorage("mark.filled") var optFilled = false
    @AppStorage("mark.rounded") var optRounded = false
    @AppStorage("mark.dashed") var optDashed = false
    @AppStorage("mark.cap") var optCap = 0
    @AppStorage("mark.textBox") var optBox = false
    @AppStorage("mark.bold") var optBold = true
    @AppStorage("mark.textSize") var optTextSize = 1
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
    @State private var anchor: CGPoint = .zero
    @State private var moveBase: MarkItem?
    @AppStorage(MarkBeauty.onKey) private var beautify = false
    @State private var styleSets: [MarkStyleSet] = MarkStyleSet.all()
    @State private var askStyleName = false
    @State private var styleName = ""
    @State private var quickPNG: Data?
    @State private var quickProblem: String?
    @State private var mosaic: MosaicGrid?
    @State private var hasKeyboard = GCKeyboard.coalesced != nil

    /// A text mark or a name is being typed: the letter keys belong to the text.
    private var typingNow: Bool { askText || askStyleName || quickPNG != nil }

    private enum DragMode: Equatable { case draw, endA, endB, bend, move, corner, size }

    private var selectedIndex: Int? {
        guard let id = selected else { return nil }
        return state.items.firstIndex { $0.id == id }
    }
    private var colour: Int { selectedIndex.map { state.items[$0].colour } ?? colours[tool] ?? 0 }
    private var thick: Int { selectedIndex.map { state.items[$0].thickness } ?? thickness }
    /// The tool whose options are shown: the selected mark's, else the current one.
    private var optionTool: MarkTool { selectedIndex.map { state.items[$0].tool } ?? tool }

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
        .onReceive(NotificationCenter.default.publisher(for: .GCKeyboardDidConnect)) { _ in hasKeyboard = GCKeyboard.coalesced != nil }
        .onReceive(NotificationCenter.default.publisher(for: .GCKeyboardDidDisconnect)) { _ in hasKeyboard = GCKeyboard.coalesced != nil }
        .background { keyboardKeys }
        .onReceive(NotificationCenter.default.publisher(for: .deviceShaken)) { _ in undo() }
        .alert("Text", isPresented: $askText) {
            TextField("Text", text: $typed)
            Button("Add") { addText() }
            Button("Cancel", role: .cancel) { typed = "" }
        } message: { Text("Type the words to put on the picture.") }
        .alert("This picture could not be opened", isPresented: $failed) {
            Button("OK", action: cancel)
        }
        .alert("Save style", isPresented: $askStyleName) {
            TextField("Name", text: $styleName)
            Button("Save") { saveStyle() }
            Button("Cancel", role: .cancel) { styleName = "" }
        } message: { Text("Keeps the colours, thickness and options you use now.") }
        .alert("Cannot send to \(QuickSend.name)", isPresented: Binding(get: { quickProblem != nil }, set: { if !$0 { quickProblem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(quickProblem ?? "") }
        .sheet(isPresented: Binding(get: { quickPNG != nil }, set: { if !$0 { quickPNG = nil } })) {
            if let png = quickPNG { MessageComposer(png: png) { quickPNG = nil }.ignoresSafeArea() }
        }
    }

    // MARK: Hardware keyboard

    /// The Mac's letters. Invisible buttons, switched off while something is being typed.
    private var keyboardKeys: some View {
        ZStack {
            ForEach(MarkTool.allCases) { t in
                Button("") { tool = t }
                    .keyboardShortcut(KeyEquivalent(Character(t.key.lowercased())), modifiers: [])
            }
            Button("") {
                if selected != nil { selected = nil } else if tool != .select { tool = .select }
            }
            .keyboardShortcut(.escape, modifiers: [])
            Button("") { deleteSelected() }.keyboardShortcut(.delete, modifiers: []).disabled(selectedIndex == nil)
            Button("") { deleteSelected() }.keyboardShortcut(.deleteForward, modifiers: []).disabled(selectedIndex == nil)
        }
        .disabled(typingNow)
        .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
    }

    // MARK: More menu

    private var moreMenu: some View {
        Menu {
            Menu("Style", systemImage: "paintpalette") {
                ForEach(styleSets) { s in Button(s.name) { applyStyle(s) } }
                if !styleSets.isEmpty { Divider() }
                Button("Save current style…", systemImage: "plus") { styleName = ""; askStyleName = true }
                if !styleSets.isEmpty {
                    Menu("Remove") {
                        ForEach(styleSets) { s in
                            Button(s.name, role: .destructive) { MarkStyleSet.remove(s.name); styleSets = MarkStyleSet.all() }
                        }
                    }
                }
            }
            Toggle("Beautify", systemImage: "sparkles", isOn: $beautify)
            Button("Send to \(QuickSend.name)", systemImage: "message") { quickSend() }
                .disabled(image == nil)
        } label: { Label("More", systemImage: "ellipsis.circle").labelStyle(MarkSmallLabel()) }
        .buttonStyle(.borderless).tint(Palette.guide)
        .accessibilityIdentifier("mark.more")
    }

    private func saveStyle() {
        let name = styleName.trimmingCharacters(in: .whitespaces)
        styleName = ""
        guard !name.isEmpty else { return }
        MarkStyleSet.put(MarkStyleSet(name: name,
            colours: Dictionary(uniqueKeysWithValues: colours.map { ($0.key.rawValue, $0.value) }),
            thickness: thickness, filled: optFilled, rounded: optRounded, dashed: optDashed,
            cap: optCap, box: optBox, bold: optBold, textSize: optTextSize))
        styleSets = MarkStyleSet.all()
    }

    private func applyStyle(_ s: MarkStyleSet) {
        for (k, v) in s.colours { if let t = MarkTool(rawValue: k) { colours[t] = v } }
        thickness = s.thickness; optFilled = s.filled; optRounded = s.rounded; optDashed = s.dashed
        optCap = s.cap; optBox = s.box; optBold = s.bold; optTextSize = s.textSize
    }

    @MainActor private func quickSend() {
        guard !QuickSend.address.isEmpty else {
            quickProblem = "Add \(QuickSend.name)'s phone number or email in Settings › Marking."; return
        }
        guard MFMessageComposeViewController.canSendText() else {
            quickProblem = "This device cannot send messages."; return
        }
        guard let out = rendered() else { failed = true; return }
        quickPNG = out.pngData()
    }

    // MARK: Header

    private var header: some View {
        HStack {
            Button("Cancel", action: cancel).lineLimit(1).fixedSize().buttonStyle(.bordered).tint(.secondary).accessibilityIdentifier("mark.cancel")
            Spacer(minLength: 4)
            Button { undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward").labelStyle(MarkSmallLabel()) }
                .buttonStyle(.borderless).tint(Palette.guide)
                .disabled(history.isEmpty || typingNow)
                .keyboardShortcut("z", modifiers: .command)
                .accessibilityIdentifier("mark.undo")
            Button { redo() } label: { Label("Redo", systemImage: "arrow.uturn.forward").labelStyle(MarkSmallLabel()) }
                .buttonStyle(.borderless).tint(Palette.guide)
                .disabled(future.isEmpty || typingNow)
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .accessibilityIdentifier("mark.redo")
            moreMenu
            Spacer()
            if sendTargets.isEmpty {
                Button { finish() } label: { Label(sendTitle, systemImage: "paperplane.fill").lineLimit(1).fixedSize() }
                    .buttonStyle(.borderedProminent).tint(Palette.send)
                    .disabled(image == nil || typingNow)
                    .keyboardShortcut(.return, modifiers: .command)
                    .accessibilityIdentifier("mark.done")
            } else {
                HStack(spacing: 6) {
                    ForEach(sendTargets, id: \.self) { t in
                        Button { guard !sentOnce else { return }; sentOnce = true; sendTo(t); finish() } label: {
                            Image(systemName: ShareRule.symbol(t)).font(.system(size: 22, weight: .semibold))
                                .frame(width: 30, height: 26)
                        }
                        .buttonStyle(.borderedProminent).tint(Palette.send)
                        .disabled(image == nil || typingNow || sentOnce)
                        .accessibilityLabel("Send to \(t)")
                        .accessibilityIdentifier("mark.send.\(t)")
                    }
                }
            }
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
                        MarkedPicture(image: image, items: state.items + (draft.map { [$0] } ?? []), start: start, letters: letters, mosaic: mosaic)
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

    // MARK: Selected mark: frame, handles, hit test

    private func fitToScreen(_ p: CGPoint, _ geo: Geo) -> CGPoint {
        CGPoint(x: (p.x - geo.fit.width / 2) * zoom + pan.width + geo.area.width / 2,
                y: (p.y - geo.fit.height / 2) * zoom + pan.height + geo.area.height / 2)
    }
    /// The mark's outline on the screen.
    private func screenFrame(_ it: MarkItem, _ geo: Geo) -> CGRect {
        let f = MarkDrawing.frame(of: it, size: geo.fit)
        let o = fitToScreen(f.origin, geo)
        return CGRect(x: o.x, y: o.y, width: f.width * zoom, height: f.height * zoom)
    }
    private func corners(_ f: CGRect) -> [CGPoint] {
        [CGPoint(x: f.minX, y: f.minY), CGPoint(x: f.maxX, y: f.minY), CGPoint(x: f.maxX, y: f.maxY), CGPoint(x: f.minX, y: f.maxY)]
    }
    /// Where the round handles of a selected mark sit (screen).
    private func handlePoints(_ it: MarkItem, _ geo: Geo) -> [CGPoint] {
        switch it.tool {
        case .arrow, .line: return [toScreen(it.a, geo), toScreen(it.b, geo)]
        case .rectangle, .hide: return corners(screenFrame(it, geo))
        case .text: let f = screenFrame(it, geo); return [CGPoint(x: f.maxX, y: f.maxY)]
        case .counter: let f = screenFrame(it, geo); return [CGPoint(x: f.midX + f.width * 0.3536, y: f.midY + f.height * 0.3536)]
        default: return []
        }
    }

    @ViewBuilder private func handles(_ geo: Geo) -> some View {
        if let i = selectedIndex, state.items[i].tool != .crop {
            let it = state.items[i]
            let frame = screenFrame(it, geo).insetBy(dx: -8, dy: -8)
            let pts = handlePoints(it, geo)
            ZStack {
                Path { $0.addRect(frame) }
                    .stroke(MarkPalette.colours[4], style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                ForEach(pts.indices, id: \.self) { n in
                    Circle().fill(Color.white).frame(width: 14, height: 14)
                        .overlay(Circle().strokeBorder(MarkPalette.colours[it.tool == .arrow ? it.colour : 4], lineWidth: 3))
                        .shadow(radius: 1.5).position(pts[n])
                }
                if it.tool == .arrow {
                    let m = ArrowGeometry.middle(pts[0], pts[1], it.bend)
                    Circle().fill(Palette.waiting).frame(width: 18, height: 18)
                        .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
                        .shadow(radius: 1.5).position(m)
                }
            }
            .allowsHitTesting(false)
            .accessibilityIdentifier(it.tool == .arrow ? "mark.arrow.handles" : "mark.handles")
        }
    }

    /// Which handle of the selected mark the touch is on.
    private func handleHit(_ it: MarkItem, _ loc: CGPoint, _ geo: Geo) -> DragMode? {
        let pts = handlePoints(it, geo)
        var hits: [(DragMode, CGFloat, Int)] = pts.enumerated().map { n, p in
            let mode: DragMode
            switch it.tool {
            case .arrow, .line: mode = n == 0 ? .endA : .endB
            case .rectangle, .hide: mode = .corner
            default: mode = .size
            }
            return (mode, hypot(loc.x - p.x, loc.y - p.y), n)
        }
        if it.tool == .arrow, pts.count == 2 {
            let m = ArrowGeometry.middle(pts[0], pts[1], it.bend)
            hits.append((.bend, hypot(loc.x - m.x, loc.y - m.y), 0))
        }
        guard let h = hits.filter({ $0.1 <= 26 }).min(by: { $0.1 < $1.1 }) else { return nil }
        if h.0 == .corner {
            let x0 = min(it.a.x, it.b.x), x1 = max(it.a.x, it.b.x), y0 = min(it.a.y, it.b.y), y1 = max(it.a.y, it.b.y)
            let c = [CGPoint(x: x0, y: y0), CGPoint(x: x1, y: y0), CGPoint(x: x1, y: y1), CGPoint(x: x0, y: y1)]
            anchor = c[(h.2 + 2) % 4]
        }
        return h.0
    }

    /// The topmost mark within about a finger's width of the touch.
    private func item(at loc: CGPoint, _ geo: Geo) -> UUID? {
        let tol: CGFloat = 22
        for it in state.items.reversed() {
            let hit: Bool
            switch it.tool {
            case .arrow:
                hit = ArrowGeometry.distance(from: loc, a: toScreen(it.a, geo), b: toScreen(it.b, geo), bend: it.bend) <= tol
            case .line:
                hit = ArrowGeometry.segmentDistance(loc, toScreen(it.a, geo), toScreen(it.b, geo)) <= tol
            case .hide:
                hit = screenFrame(it, geo).insetBy(dx: -tol, dy: -tol).contains(loc)
            case .rectangle:
                let f = screenFrame(it, geo)
                if it.filled { hit = f.insetBy(dx: -tol, dy: -tol).contains(loc) }
                else { hit = f.insetBy(dx: -tol, dy: -tol).contains(loc) && !f.insetBy(dx: tol, dy: tol).contains(loc) }
            case .pen:
                let pts = it.points.map { toScreen($0, geo) }
                if pts.count == 1 { hit = hypot(loc.x - pts[0].x, loc.y - pts[0].y) <= tol }
                else { hit = pts.count > 1 && (1..<pts.count).contains { ArrowGeometry.segmentDistance(loc, pts[$0 - 1], pts[$0]) <= tol } }
            case .text:
                hit = screenFrame(it, geo).insetBy(dx: -12, dy: -12).contains(loc)
            case .counter:
                let f = screenFrame(it, geo)
                hit = hypot(loc.x - f.midX, loc.y - f.midY) <= f.width / 2 + 12
            default: hit = false
            }
            if hit { return it.id }
        }
        return nil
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

    private func make(_ t: MarkTool) -> MarkItem {
        var it = MarkItem(tool: t, colour: colours[t] ?? 0, thickness: thickness)
        it.filled = optFilled; it.rounded = optRounded; it.dashed = optDashed; it.cap = optCap
        it.box = optBox; it.bold = optBold; it.textSize = optTextSize
        return it
    }

    private func began(_ loc: CGPoint, _ geo: Geo) {
        mode = .draw
        editBase = nil; moveBase = nil
        dragStartPoint = clamp(toNorm(loc, geo))
        guard tool == .select || tool == .arrow else { return }
        if let i = selectedIndex, let m = handleHit(state.items[i], loc, geo) { mode = m; editBase = state; return }
        if tool == .select {
            if let id = item(at: loc, geo), let it = state.items.first(where: { $0.id == id }) {
                selected = id; mode = .move; editBase = state; moveBase = it
            } else { selected = nil }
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
            case .move:
                if let base = moveBase {
                    let raw = toNorm(loc, geo)
                    state.items[i] = base.translated(by: CGPoint(x: raw.x - s.x, y: raw.y - s.y))
                }
            case .corner:
                state.items[i].a = anchor; state.items[i].b = p
            case .size:
                var it = state.items[i]
                var best = (it.tool == .text ? it.textSize : it.thickness, CGFloat.greatestFiniteMagnitude)
                for k in 0..<(it.tool == .text ? MarkPalette.textSize.count : 3) {
                    if it.tool == .text { it.textSize = k } else { it.thickness = k }
                    let h = handlePointsFor(it, geo)
                    let d = hypot(loc.x - h.x, loc.y - h.y)
                    if d < best.1 { best = (k, d) }
                }
                if it.tool == .text { state.items[i].textSize = best.0 } else { state.items[i].thickness = best.0 }
            case .draw: break
            }
            return
        }
        switch tool {
        case .select: break
        case .arrow, .rectangle, .line, .hide:
            var it = make(tool); it.a = s; it.b = p
            draft = it
        case .pen:
            if draft == nil { var it = make(.pen); it.points = [s]; draft = it }
            draft?.points.append(p)
        case .text:
            break
        case .counter:
            var it = make(.counter); it.a = p
            draft = it
        case .crop:
            draftCrop = CGRect(x: min(s.x, p.x), y: min(s.y, p.y), width: abs(p.x - s.x), height: abs(p.y - s.y))
        }
    }

    private func handlePointsFor(_ it: MarkItem, _ geo: Geo) -> CGPoint { handlePoints(it, geo).first ?? .zero }

    private func ended(_ loc: CGPoint, _ geo: Geo) {
        defer { draft = nil; draftCrop = nil; mode = .draw; editBase = nil; moveBase = nil }
        if mode != .draw {
            if let base = editBase, base != state { history.append(base); future = [] }
            return
        }
        let p = clamp(toNorm(loc, geo))
        let s = dragStartPoint
        // How far the finger travelled, in screen points.
        let sp = toScreen(s, geo), ep = toScreen(p, geo)
        let travelled = hypot(ep.x - sp.x, ep.y - sp.y)
        let size = CGSize(width: geo.fit.width * zoom, height: geo.fit.height * zoom)
        switch tool {
        case .select: break
        case .arrow, .rectangle, .line, .hide:
            if travelled > 6 {
                var it = make(tool); it.a = s; it.b = p
                add(it)
                selected = tool == .arrow ? it.id : nil
            } else if tool == .arrow {
                selected = arrow(near: loc, geo)
            }
        case .pen:
            if var it = draft { it.points = MarkDrawing.smooth(it.points); add(it) }
        case .counter:
            var it = make(.counter); it.a = p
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

    private func push() { history.append(state); future = [] }
    private func add(_ it: MarkItem) { push(); state.items.append(it) }
    private func undo() {
        if let last = history.popLast() { future.append(state); state = last; if selectedIndex == nil { selected = nil } }
    }
    private func redo() {
        if let next = future.popLast() { history.append(state); state = next; if selectedIndex == nil { selected = nil } }
    }

    private func setColour(_ c: Int) {
        if let i = selectedIndex {
            if state.items[i].colour != c { push(); state.items[i].colour = c }
            colours[state.items[i].tool] = c
        } else { colours[tool] = c }
    }
    private func setThickness(_ t: Int) {
        if let i = selectedIndex {
            if state.items[i].thickness != t { push(); state.items[i].thickness = t }
        }
        thickness = t
    }
    private func duplicate() {
        guard let i = selectedIndex else { return }
        push()
        var c = state.items[i].translated(by: CGPoint(x: 0.03, y: 0.03))
        c.id = UUID()
        state.items.append(c)
        selected = c.id
    }
    private func deleteSelected() {
        guard let i = selectedIndex else { return }
        push(); state.items.remove(at: i); selected = nil
    }

    /// A control for one option: changes the default for new marks and, if a mark is selected, that mark (one undo step).
    private func optBinding<T: Equatable>(_ kp: WritableKeyPath<MarkItem, T>, _ opt: Binding<T>) -> Binding<T> {
        Binding(get: { if let i = selectedIndex { return state.items[i][keyPath: kp] }; return opt.wrappedValue },
                set: { v in
                    opt.wrappedValue = v
                    if let i = selectedIndex, state.items[i][keyPath: kp] != v { push(); state.items[i][keyPath: kp] = v }
                })
    }

    private func addText() {
        let t = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        typed = ""
        guard !t.isEmpty else { return }
        var it = make(.text); it.a = textAt; it.text = t
        add(it)
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: 6) {
            Text(selectedIndex == nil || tool == .select ? tool.hint : "Drag the handles to change it.")
                .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            optionsRow
            if tool == .crop {
                HStack(spacing: 6) {
                    Button { if state.crop != nil { push(); state.crop = nil } } label: { Label("Reset crop", systemImage: "arrow.counterclockwise") }
                        .buttonStyle(.bordered).tint(MarkPalette.chrome(tool.defaultColour))
                        .disabled(state.crop == nil).accessibilityIdentifier("mark.resetcrop")
                    Spacer()
                }
            } else if optionTool != .hide && (tool != .select || selectedIndex != nil) {
                HStack(spacing: 6) {
                    ForEach(MarkPalette.colours.indices, id: \.self) { i in
                        Button { setColour(i) } label: {
                            Circle().fill(MarkPalette.colours[i]).frame(width: 24, height: 24).overlay(Circle().strokeBorder(Color.secondary.opacity(i == 6 ? 0.8 : 0), lineWidth: 1))
                                .overlay(Circle().strokeBorder(Color.primary, lineWidth: i == colour ? 3 : 0).padding(-3))
                        }
                        .buttonStyle(.plain).padding(2)
                        .accessibilityLabel(MarkPalette.names[i]).accessibilityIdentifier("mark.colour.\(i)")
                    }
                    Spacer(minLength: 4)
                    if optionTool != .text {
                        ForEach(0..<3, id: \.self) { t in
                            Button { setThickness(t) } label: {
                                Capsule().fill(MarkPalette.chrome(colour)).frame(width: 22, height: CGFloat(3 + t * 3))
                                    .frame(width: 34, height: 30)
                                    .background(RoundedRectangle(cornerRadius: 7).fill(t == thick ? Color.secondary.opacity(0.25) : Color.clear))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(["Thin", "Medium", "Thick"][t]).accessibilityIdentifier("mark.thickness.\(t)")
                        }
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
            HStack(spacing: 2) {
                ForEach(MarkTool.allCases) { t in
                    Button { tool = t } label: {
                        VStack(spacing: 1) {
                            Image(systemName: t.symbol).font(.system(size: 18, weight: .medium))
                            Text(t.title).font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 5)
                        .foregroundStyle(t == tool ? MarkPalette.onChrome(colours[t] ?? t.defaultColour) : MarkPalette.chrome(colours[t] ?? t.defaultColour))
                        .background(RoundedRectangle(cornerRadius: 9).fill(t == tool ? MarkPalette.chrome(colours[t] ?? t.defaultColour) : Color.clear))
                        .overlay(alignment: .topTrailing) {
                            if hasKeyboard {
                                Text(t.key).font(.system(size: 9, weight: .semibold, design: .rounded))
                                    .foregroundStyle(t == tool ? MarkPalette.onChrome(colours[t] ?? t.defaultColour).opacity(0.75) : Color.secondary)
                                    .padding(.top, 2).padding(.trailing, 3)
                            }
                        }
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("mark.tool.\(t.rawValue)")
                }
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(.bar)
    }

    /// Actions on the selected mark, then the options of the current tool or selected mark.
    @ViewBuilder private var optionsRow: some View {
        let sel = selectedIndex
        let ot = optionTool
        let hasOpts = (tool != .select || sel != nil) && [.rectangle, .line, .text].contains(ot)
        if sel != nil || hasOpts {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    if let i = sel {
                        Button { duplicate() } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                            .buttonStyle(.bordered).tint(MarkPalette.colours[4]).controlSize(.small)
                            .accessibilityIdentifier("mark.duplicate")
                        Button(role: .destructive) { deleteSelected() } label: { Label("Delete", systemImage: "trash") }
                            .buttonStyle(.bordered).tint(.red).controlSize(.small)
                            .accessibilityIdentifier("mark.delete")
                        if state.items[i].tool == .arrow {
                            Button { push(); state.items[i].bend = 0 } label: { Label("Straighten", systemImage: "arrow.up.right") }
                                .buttonStyle(.bordered).tint(Palette.waiting).controlSize(.small)
                                .disabled(abs(state.items[i].bend) < 0.0001)
                                .accessibilityIdentifier("mark.straighten")
                        }
                    }
                    if hasOpts {
                        switch ot {
                        case .rectangle:
                            optToggle("Fill", "square.fill", optBinding(\.filled, $optFilled), "mark.opt.fill")
                            optToggle("Rounded", "app", optBinding(\.rounded, $optRounded), "mark.opt.rounded")
                        case .line:
                            optToggle("Dashed", "line.3.horizontal", optBinding(\.dashed, $optDashed), "mark.opt.dashed")
                            Picker("Ends", selection: optBinding(\.cap, $optCap)) {
                                Text("Plain").tag(0); Text("Dot").tag(1); Text("Bar").tag(2)
                            }
                            .pickerStyle(.segmented).frame(width: 170).accessibilityIdentifier("mark.opt.cap")
                        default:
                            optToggle("Box", "rectangle.fill", optBinding(\.box, $optBox), "mark.opt.box")
                            optToggle("Bold", "bold", optBinding(\.bold, $optBold), "mark.opt.bold")
                            Picker("Size", selection: optBinding(\.textSize, $optTextSize)) {
                                ForEach(MarkPalette.textOrder, id: \.index) { Text($0.name).tag($0.index) }
                            }
                            .pickerStyle(.segmented).frame(width: 210).accessibilityIdentifier("mark.opt.size")
                        }
                    }
                }
            }
        }
    }

    private func optToggle(_ title: String, _ symbol: String, _ on: Binding<Bool>, _ id: String) -> some View {
        Toggle(isOn: on) { Label(title, systemImage: symbol) }
            .toggleStyle(.button).controlSize(.small)
            .tint(MarkPalette.chrome(colour))
            .accessibilityIdentifier(id)
    }

    // MARK: Open and finish

    private func load() {
        guard image == nil else { return }
        if let u = MarkImage.load(source.url, maxSide: displayMaxSide, maxPixels: nil) {
            image = u
            mosaic = MosaicGrid(u)
            if let s = initialState { state = s }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-hoDemoSelect"), let a = state.items.first(where: { $0.tool == .arrow }) {
                tool = .select
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { selected = a.id }
            }
            #endif
        } else { failed = true }
    }

    /// The marked picture at full size, cropped, and on a background when Beautify is on.
    @MainActor private func rendered() -> UIImage? {
        guard let shown = image else { return nil }
        // Always the whole picture at full resolution (in the Share sheet, up to its memory budget).
        let image = displayMaxSide == nil ? shown : (MarkImage.load(source.url, maxSide: nil, maxPixels: exportMaxPixels) ?? shown)
        let size = image.size
        let content = MarkedPicture(image: image, items: state.items, start: start, letters: letters, mosaic: state.items.contains { $0.tool == .hide } ? MosaicGrid(image) : nil).frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 1
        guard var out = renderer.uiImage else { return nil }
        if let c = state.crop, let cg = out.cgImage {
            let rect = CGRect(x: c.minX * size.width, y: c.minY * size.height, width: c.width * size.width, height: c.height * size.height).integral
            if let cropped = cg.cropping(to: rect) { out = UIImage(cgImage: cropped) }
        }
        return beautify ? MarkBeauty.apply(out) : out
    }

    /// With a Hide mark: the whole picture with only the hidden areas turned into the mosaic (same drawing as the finished picture). Without one: nil.
    @MainActor private func hiddenOnlyPicture() -> UIImage? {
        let hides = state.items.filter { $0.tool == .hide }
        guard !hides.isEmpty, let shown = image else { return nil }
        let full = displayMaxSide == nil ? shown : (MarkImage.load(source.url, maxSide: nil, maxPixels: exportMaxPixels) ?? shown)
        let content = MarkedPicture(image: full, items: hides, start: start, letters: letters, mosaic: MosaicGrid(full))
            .frame(width: full.size.width, height: full.size.height)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 1
        return renderer.uiImage
    }

    @MainActor private func finish() {
        guard image != nil else { return }
        if state.isEmpty && !beautify { done(.original); return }
        guard let out = rendered(), let data = out.pngData() else { failed = true; return }
        if keepsHistory && !state.isEmpty {
            MarkHistory.store(session: source.session, original: source.url, name: source.name,
                              state: state, start: start, letters: letters, finished: out, hiddenBase: hiddenOnlyPicture())
        }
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

/// A symbol with its word underneath, small (Undo, Redo, More in the Mark header).
struct MarkSmallLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 1) { configuration.icon.font(.body); configuration.title.font(.caption2) }
            .frame(minWidth: 40)
    }
}

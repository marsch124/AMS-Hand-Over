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
    /// 0.51: each tool keeps its own colour and its own thickness between pictures.
    @State var colours: [MarkTool: Int] = MarkPrefs.colours()
    @State var sizes: [MarkTool: Int] = MarkPrefs.sizes()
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
    /// 0.53: the finger rested at the end of the arrow being drawn, so it is straight.
    @State private var straight = false
    @State private var restAt = CGPoint.zero
    @State private var restWork: DispatchWorkItem?
    @State private var dragStart: CGPoint?
    @State private var askText = false
    /// 0.52: the note under the picture is being typed.
    @State private var askNote = false
    @State private var noteTyped = ""
    @FocusState private var noteFocus: Bool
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
    /// Where the finger went down, not held inside the picture (for moving by a distance).
    @State private var dragStartRaw: CGPoint = .zero
    /// Crop, like in Photos: the sides the finger holds (nil = a new frame is drawn), and the frame when the drag began.
    @State private var cropGrip: CropRule.Grip?
    @State private var cropBase: CGRect = CropRule.whole
    /// Text size by a corner: the corner that stays put (picture as drawn) and how far the finger began from it.
    @State private var scaleAnchor: CGPoint = .zero
    @State private var scaleStart: CGFloat = 1
    /// The text being changed (nil = a new text is typed), and whether this touch is a second tap on a selected text.
    @State private var editingID: UUID?
    @State private var tapAgain = false
    /// Where the finger went down on the screen, and where a new text stood then (a pinch puts it back).
    @State private var dragStartLoc: CGPoint = .zero
    @State private var textAtBase: CGPoint?
    /// Changing a text: the picture and its undo steps as they were when the typing box opened.
    @State private var typingBase: (state: MarkState, history: [MarkState], future: [MarkState])?
    @Environment(\.verticalSizeClass) private var heightClass
    @FocusState private var textFocus: Bool
    @AppStorage(MarkBeauty.onKey) private var beautify = false
    @State private var styleSets: [MarkStyleSet] = MarkStyleSet.all()
    @State private var askStyleName = false
    @State private var styleName = ""
    @State private var quickPNG: Data?
    @State private var quickProblem: String?
    @State private var mosaic: MosaicGrid?
    @State private var hasKeyboard = GCKeyboard.coalesced != nil

    /// A text mark or a name is being typed: the letter keys belong to the text.
    private var typingNow: Bool { askText || askNote || askStyleName || quickPNG != nil }
    /// A typing box (a text on the picture, or the note under it) is open in place of the tools.
    private var panelOpen: Bool { askText || askNote }

    private enum DragMode: Equatable { case draw, endA, endB, bend, move, corner(Int), edge(Int), size, scale(Int) }
    /// One round handle of the selected mark: where it sits on the screen and what dragging it does.
    private struct Spot { var at: CGPoint; var mode: DragMode; var small = false }

    private var selectedIndex: Int? {
        guard let id = selected else { return nil }
        return state.items.firstIndex { $0.id == id }
    }
    private var colour: Int { selectedIndex.map { state.items[$0].colour } ?? colours[tool] ?? 0 }
    private var thick: Int { selectedIndex.map { state.items[$0].thickness } ?? sizes[tool] ?? 1 }
    /// The tool whose options are shown: the selected mark's, else the current one.
    private var optionTool: MarkTool { selectedIndex.map { state.items[$0].tool } ?? tool }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                canvasArea
                if askText { textPanel } else if askNote { notePanel } else { controls }
            }
            .background(Color(.systemGroupedBackground))
            .toolbar(.hidden, for: .navigationBar)
        }
        .task { load() }
        .onChange(of: tool) { _, _ in selected = nil }
        .onReceive(NotificationCenter.default.publisher(for: .GCKeyboardDidConnect)) { _ in hasKeyboard = GCKeyboard.coalesced != nil }
        .onReceive(NotificationCenter.default.publisher(for: .GCKeyboardDidDisconnect)) { _ in hasKeyboard = GCKeyboard.coalesced != nil }
        .background { keyboardKeys }
        .onReceive(NotificationCenter.default.publisher(for: .deviceShaken)) { _ in if !typingNow { undo() } }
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
            Toggle(isOn: $beautify) {
                Label { Text("Beautify"); Text("Background, round corners, shadow") } icon: { Image(systemName: "sparkles") }
            }
            Button("Send to \(QuickSend.name)", systemImage: "message") { quickSend() }
                .disabled(image == nil)
        } label: { MarkRoundIcon(symbol: "ellipsis") }
        .disabled(panelOpen)
        .accessibilityLabel("More")
        .accessibilityIdentifier("mark.more")
    }

    private func saveStyle() {
        let name = styleName.trimmingCharacters(in: .whitespaces)
        styleName = ""
        guard !name.isEmpty else { return }
        MarkStyleSet.put(MarkStyleSet(name: name,
            colours: Dictionary(uniqueKeysWithValues: colours.map { ($0.key.rawValue, $0.value) }),
            thickness: sizes[tool] ?? 1, filled: optFilled, rounded: optRounded, dashed: optDashed,
            cap: optCap, box: optBox, bold: optBold, textSize: optTextSize,
            sizes: Dictionary(uniqueKeysWithValues: sizes.map { ($0.key.rawValue, $0.value) })))
        styleSets = MarkStyleSet.all()
    }

    private func applyStyle(_ s: MarkStyleSet) {
        for (k, v) in s.colours { if let t = MarkTool(rawValue: k), MarkPalette.colours.indices.contains(v) || v == t.defaultColour { colours[t] = v; MarkPrefs.keep(colour: v, for: t) } }
        for t in MarkTool.allCases {
            let v = s.sizes?[t.rawValue] ?? s.thickness
            if (0...2).contains(v) { sizes[t] = v; MarkPrefs.keep(size: v, for: t) }
        }
        optFilled = s.filled; optRounded = s.rounded; optDashed = s.dashed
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
        HStack(spacing: 8) {
            Button("Cancel", action: cancel).lineLimit(1).fixedSize().buttonStyle(.bordered).tint(.secondary)
                .disabled(panelOpen)    // while words are typed, the typing box has its own Cancel; this one would close the picture
                .accessibilityIdentifier("mark.cancel")
            Spacer(minLength: 2)
            Button { undo() } label: { MarkRoundIcon(symbol: "arrow.uturn.backward") }
                .buttonStyle(.plain)
                .disabled(history.isEmpty || typingNow)
                .keyboardShortcut("z", modifiers: .command)
                .accessibilityLabel("Undo").accessibilityIdentifier("mark.undo")
            Button { redo() } label: { MarkRoundIcon(symbol: "arrow.uturn.forward") }
                .buttonStyle(.plain)
                .disabled(future.isEmpty || typingNow)
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .accessibilityLabel("Redo").accessibilityIdentifier("mark.redo")
            moreMenu
            Spacer(minLength: 2)
            if sendTargets.isEmpty {
                Button { finish() } label: {
                    Label(sendTitle, systemImage: "paperplane.fill").font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize()
                }
                .buttonStyle(MarkSendStyle())
                .disabled(image == nil || typingNow)
                .keyboardShortcut(panelOpen ? nil : KeyboardShortcut(.return, modifiers: .command))
                .accessibilityIdentifier("mark.done")
            } else {
                HStack(spacing: 6) {
                    ForEach(sendTargets, id: \.self) { t in
                        Button { guard !sentOnce else { return }; sentOnce = true; sendTo(t); finish() } label: {
                            Image(systemName: ShareRule.symbol(t)).font(.system(size: 21, weight: .semibold))
                                .frame(width: 30)
                        }
                        .buttonStyle(MarkSendStyle())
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
                // With the Crop tool the picture steps in a little, as in Photos, so the frame's corners show all round.
                let room = tool == .crop ? CGSize(width: max(40, g.size.width - 28), height: max(40, g.size.height - 28)) : g.size
                let fit = fitted(image.size, in: room)
                let geo = Geo(area: g.size, fit: fit)
                ZStack {
                    MarkedPicture(image: image, items: shownItems, start: start, letters: letters, mosaic: mosaic)
                        .frame(width: fit.width, height: fit.height)
                        .scaleEffect(zoom)
                        .offset(pan)
                    cropLayer(geo)
                    if !panelOpen { handles(geo) }
                    typingCaret(geo)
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
    /// A touch on the screen as a point of the picture as drawn (before zoom and pan).
    private func toFit(_ loc: CGPoint, _ geo: Geo) -> CGPoint {
        CGPoint(x: (loc.x - geo.area.width / 2 - pan.width) / zoom + geo.fit.width / 2,
                y: (loc.y - geo.area.height / 2 - pan.height) / zoom + geo.fit.height / 2)
    }
    /// The outline drawn round a selected mark (a little outside a text, so the handles stay off the letters).
    private func outline(_ it: MarkItem, _ geo: Geo) -> CGRect {
        let f = screenFrame(it, geo)
        return it.tool == .text ? f.insetBy(dx: -6, dy: -6) : f
    }
    /// The round handles of a selected mark. A box has its four corners and, when it is big enough, its four sides;
    /// a text has four corners that make it smoothly bigger or smaller.
    private func spots(_ it: MarkItem, _ geo: Geo) -> [Spot] {
        switch it.tool {
        case .arrow, .line:
            return [Spot(at: toScreen(it.a, geo), mode: .endA), Spot(at: toScreen(it.b, geo), mode: .endB)]
        case .rectangle, .hide:
            let f = screenFrame(it, geo)
            var s = corners(f).enumerated().map { Spot(at: $0.element, mode: .corner($0.offset)) }
            if f.width >= 64 {
                s.append(Spot(at: CGPoint(x: f.midX, y: f.minY), mode: .edge(0), small: true))
                s.append(Spot(at: CGPoint(x: f.midX, y: f.maxY), mode: .edge(2), small: true))
            }
            if f.height >= 64 {
                s.append(Spot(at: CGPoint(x: f.maxX, y: f.midY), mode: .edge(1), small: true))
                s.append(Spot(at: CGPoint(x: f.minX, y: f.midY), mode: .edge(3), small: true))
            }
            return s
        case .text:
            return corners(outline(it, geo)).enumerated().map { Spot(at: $0.element, mode: .scale($0.offset)) }
        case .counter:
            let f = screenFrame(it, geo)
            return [Spot(at: CGPoint(x: f.midX + f.width * 0.3536, y: f.midY + f.height * 0.3536), mode: .size)]
        default: return []
        }
    }

    @ViewBuilder private func handles(_ geo: Geo) -> some View {
        if let i = selectedIndex, state.items[i].tool != .crop {
            let it = state.items[i]
            let accent = MarkPalette.colours[4]
            let all = spots(it, geo)
            ZStack {
                if it.tool != .arrow && it.tool != .line {
                    let o = it.tool == .text ? outline(it, geo) : screenFrame(it, geo).insetBy(dx: it.tool == .pen || it.tool == .counter ? -6 : 0, dy: it.tool == .pen || it.tool == .counter ? -6 : 0)
                    Path { $0.addRect(o) }.stroke(Color.white.opacity(0.9), lineWidth: 3)
                    Path { $0.addRect(o) }.stroke(accent, lineWidth: 1.5)
                }
                ForEach(all.indices, id: \.self) { n in
                    let d: CGFloat = all[n].small ? 12 : 17
                    Circle().fill(Color.white).frame(width: d, height: d)
                        .overlay(Circle().strokeBorder(it.tool == .arrow ? MarkPalette.colours[it.colour] : accent, lineWidth: it.tool == .arrow ? 3 : 1.5))
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1).position(all[n].at)
                }
                if it.tool == .arrow, all.count == 2 {
                    let m = ArrowGeometry.middle(all[0].at, all[1].at, it.bend)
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
        let all = spots(it, geo)
        let insideText = it.tool == .text && screenFrame(it, geo).contains(loc)
        var hits: [(DragMode, CGFloat)] = all.map {
            let d = hypot(loc.x - $0.at.x, loc.y - $0.at.y)
            return ($0.mode, d + ($0.small ? 6 : 0) + (insideText && d > 13 ? 100 : 0))
        }
        if it.tool == .arrow, all.count == 2 {
            let m = ArrowGeometry.middle(all[0].at, all[1].at, it.bend)
            hits.append((.bend, hypot(loc.x - m.x, loc.y - m.y)))
        }
        guard let h = hits.filter({ $0.1 <= 26 }).min(by: { $0.1 < $1.1 }) else { return nil }
        if case .corner(let n) = h.0 {
            let x0 = min(it.a.x, it.b.x), x1 = max(it.a.x, it.b.x), y0 = min(it.a.y, it.b.y), y1 = max(it.a.y, it.b.y)
            let c = [CGPoint(x: x0, y: y0), CGPoint(x: x1, y: y0), CGPoint(x: x1, y: y1), CGPoint(x: x0, y: y1)]
            anchor = c[(n + 2) % 4]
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

    /// What is drawn on the picture: the marks, the text being typed (live) and the mark being drawn.
    private var shownItems: [MarkItem] {
        var list = state.items
        if askText {
            if let id = editingID, let i = list.firstIndex(where: { $0.id == id }) { list[i].text = typed }
            else if editingID == nil, !typed.isEmpty { var d = make(.text); d.a = textAt; d.text = typed; list.append(d) }
        }
        if let draft { list.append(draft) }
        return list
    }

    /// Before the first letter of a new text: a short bar in the text's colour shows where the words will start.
    @ViewBuilder private func typingCaret(_ geo: Geo) -> some View {
        if askText, editingID == nil, typed.isEmpty {
            let p = toScreen(textAt, geo)
            let h = max(16, MarkPalette.textFactor(optTextSize) * geo.fit.width * zoom * 1.2)
            RoundedRectangle(cornerRadius: 1.5).fill(MarkPalette.colours[min(colour, MarkPalette.colours.count - 1)])
                .frame(width: 3, height: h)
                .overlay(RoundedRectangle(cornerRadius: 1.5).strokeBorder(Color.white.opacity(0.8), lineWidth: 0.5))
                .position(x: p.x, y: p.y + h / 2)
                .allowsHitTesting(false)
        }
    }

    private func screenRect(_ r: CGRect, _ geo: Geo) -> CGRect {
        let a = toScreen(r.origin, geo), b = toScreen(CGPoint(x: r.maxX, y: r.maxY), geo)
        return CGRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y)
    }

    /// The crop frame, like the one in Photos: outside is dimmed; with the Crop tool it has thick corners and side
    /// bars to drag, and a grid of thirds while a finger is on it.
    @ViewBuilder private func cropLayer(_ geo: Geo) -> some View {
        let editing = tool == .crop
        if let r = draftCrop ?? state.crop ?? (editing ? CropRule.whole : nil) {
            let pic = screenRect(CropRule.whole, geo)
            let f = screenRect(r, geo)
            ZStack {
                Path { p in p.addRect(pic); p.addRect(f) }
                    .fill(Color.black.opacity(editing ? 0.62 : 0.5), style: FillStyle(eoFill: true))
                if editing {
                    if draftCrop != nil {
                        Path { p in
                            for k in 1...2 {
                                let x = f.minX + f.width * CGFloat(k) / 3, y = f.minY + f.height * CGFloat(k) / 3
                                p.move(to: CGPoint(x: x, y: f.minY)); p.addLine(to: CGPoint(x: x, y: f.maxY))
                                p.move(to: CGPoint(x: f.minX, y: y)); p.addLine(to: CGPoint(x: f.maxX, y: y))
                            }
                        }
                        .stroke(Color.white.opacity(0.7), lineWidth: 0.5)
                    }
                    Path { $0.addRect(f) }.stroke(Color.white, lineWidth: 1)
                    cropGrips(f).stroke(Color.white, style: StrokeStyle(lineWidth: 4, lineCap: .square, lineJoin: .miter))
                        .shadow(color: .black.opacity(0.45), radius: 1.5)
                } else {
                    Path { $0.addRect(f) }.stroke(Color.white.opacity(0.9), lineWidth: 1)
                }
            }
            .allowsHitTesting(false)
            .accessibilityIdentifier("mark.cropframe")
        }
    }

    /// Thick corners and a short bar in the middle of each side, drawn just outside the frame (on the dimmed part).
    private func cropGrips(_ f: CGRect) -> Path {
        let r = f.insetBy(dx: -2, dy: -2)
        let l = max(6, min(22, r.width / 4, r.height / 4))
        var p = Path()
        for (c, dx, dy) in [(CGPoint(x: r.minX, y: r.minY), 1.0, 1.0), (CGPoint(x: r.maxX, y: r.minY), -1.0, 1.0),
                            (CGPoint(x: r.maxX, y: r.maxY), -1.0, -1.0), (CGPoint(x: r.minX, y: r.maxY), 1.0, -1.0)] {
            p.move(to: CGPoint(x: c.x + l * dx, y: c.y)); p.addLine(to: c); p.addLine(to: CGPoint(x: c.x, y: c.y + l * dy))
        }
        if r.width > 110 {
            for y in [r.minY, r.maxY] { p.move(to: CGPoint(x: r.midX - l / 2, y: y)); p.addLine(to: CGPoint(x: r.midX + l / 2, y: y)) }
        }
        if r.height > 110 {
            for x in [r.minX, r.maxX] { p.move(to: CGPoint(x: x, y: r.midY - l / 2)); p.addLine(to: CGPoint(x: x, y: r.midY + l / 2)) }
        }
        return p
    }

    // MARK: One finger

    private func cancelDrag() {
        if let base = editBase { state = base }
        if let t = textAtBase { textAt = t }
        editBase = nil; draft = nil; draftCrop = nil; mode = .draw; cropGrip = nil; tapAgain = false; textAtBase = nil
        endRest()
    }

    private func endRest() { straight = false; restWork?.cancel(); restWork = nil }

    /// While an arrow is drawn: when the finger stays where it is for half a second, the arrow becomes straight
    /// (a short tick is felt). A finger that then moves on 20 points draws a curve again, so only a rest at the
    /// end counts, not a pause while aiming.
    private func watchRest(_ loc: CGPoint) {
        if straight {
            guard HoldRule.movedOn(from: restAt, to: loc) else { return }
            straight = false; restWork = nil
        }
        guard restWork == nil || HoldRule.moved(from: restAt, to: loc) else { return }
        restAt = loc
        restWork?.cancel()
        let work = DispatchWorkItem {
            guard tool == .arrow, mode == .draw, !straight, var it = draft, HoldRule.longEnough(dragStartLoc, restAt) else { return }
            straight = true; it.bend = 0; draft = it
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        }
        restWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + HoldRule.seconds, execute: work)
    }

    private func make(_ t: MarkTool) -> MarkItem {
        var it = MarkItem(tool: t, colour: colours[t] ?? t.defaultColour, thickness: sizes[t] ?? 1)
        it.filled = optFilled; it.rounded = optRounded; it.dashed = optDashed; it.cap = optCap
        it.box = optBox; it.bold = optBold; it.textSize = optTextSize
        return it
    }

    private func began(_ loc: CGPoint, _ geo: Geo) {
        mode = .draw
        editBase = nil; moveBase = nil; tapAgain = false
        endRest(); restAt = loc
        dragStartRaw = toNorm(loc, geo)
        dragStartPoint = clamp(dragStartRaw)
        dragStartLoc = loc
        textAtBase = nil
        if askNote { return }
        // While words are typed, a finger on the picture puts a new text there (a second finger puts it back).
        if askText { if editingID == nil { textAtBase = textAt; textAt = dragStartPoint }; return }
        if tool == .crop {
            cropBase = state.crop ?? CropRule.whole
            cropGrip = nil
            // Inside a frame that still holds the whole picture there is nothing to move: a new frame is drawn.
            if let g = CropRule.grip(at: loc, frame: screenRect(cropBase, geo), reach: 28), !(g.isMove && CropRule.isWhole(cropBase)) { cropGrip = g }
            return
        }
        guard tool == .select || tool == .arrow else { return }
        if let i = selectedIndex, let m = handleHit(state.items[i], loc, geo) {
            mode = m; editBase = state; moveBase = state.items[i]
            if case .scale(let n) = m {
                scaleAnchor = corners(MarkDrawing.frame(of: state.items[i], size: geo.fit))[(n + 2) % 4]
                let p = toFit(loc, geo)
                scaleStart = max(1, hypot(p.x - scaleAnchor.x, p.y - scaleAnchor.y))
            }
            return
        }
        if tool == .select {
            if let id = item(at: loc, geo), let it = state.items.first(where: { $0.id == id }) {
                tapAgain = selected == id && it.tool == .text
                selected = id; mode = .move; editBase = state; moveBase = it
            } else { selected = nil }
        }
    }

    private func moved(_ loc: CGPoint, _ geo: Geo) {
        let p = clamp(toNorm(loc, geo))
        let s = dragStartPoint
        if askNote { return }
        if askText { if editingID == nil { textAt = p }; return }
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
            case .edge(let n):
                // One side follows the finger; the other three stay where they were when the drag began.
                guard let base = moveBase else { break }
                var x0 = min(base.a.x, base.b.x), x1 = max(base.a.x, base.b.x), y0 = min(base.a.y, base.b.y), y1 = max(base.a.y, base.b.y)
                switch n { case 0: y0 = p.y; case 1: x1 = p.x; case 2: y1 = p.y; default: x0 = p.x }
                state.items[i].a = CGPoint(x: min(x0, x1), y: min(y0, y1))
                state.items[i].b = CGPoint(x: max(x0, x1), y: max(y0, y1))
            case .scale(let n):
                // The text grows or shrinks smoothly; the opposite corner stays where it is.
                // A finger that only rests on the corner changes nothing; a text is never made smaller by the upper limit.
                guard let base = moveBase, hypot(loc.x - dragStartLoc.x, loc.y - dragStartLoc.y) >= 4 else { break }
                let q = toFit(loc, geo)
                var it = base
                let most = max(MarkDrawing.textFactor(base), 0.5 * geo.fit.height / max(1, geo.fit.width))
                it.textScale = min(most, TextScaleRule.scaled(MarkDrawing.textFactor(base), from: scaleStart, to: hypot(q.x - scaleAnchor.x, q.y - scaleAnchor.y)))
                let f = MarkDrawing.frame(of: it, size: geo.fit)
                let fixed = (n + 2) % 4     // 0 top left, 1 top right, 2 bottom right, 3 bottom left
                let ox = scaleAnchor.x - (fixed == 1 || fixed == 2 ? f.width : 0)
                let oy = scaleAnchor.y - (fixed >= 2 ? f.height : 0)
                it.a = CGPoint(x: ox / geo.fit.width, y: oy / geo.fit.height)
                state.items[i] = it
            case .size:
                var it = state.items[i]
                var best = (it.thickness, CGFloat.greatestFiniteMagnitude)
                for k in 0..<3 {
                    it.thickness = k
                    let h = spots(it, geo).first?.at ?? .zero
                    let d = hypot(loc.x - h.x, loc.y - h.y)
                    if d < best.1 { best = (k, d) }
                }
                state.items[i].thickness = best.0
            case .draw: break
            }
            return
        }
        switch tool {
        case .select: break
        case .arrow, .rectangle, .line, .hide:
            var it = make(tool); it.a = s; it.b = p
            if tool == .arrow { watchRest(loc); if straight { it.bend = 0 } }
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
            if let g = cropGrip {
                let raw = toNorm(loc, geo)
                let d = CGPoint(x: raw.x - dragStartRaw.x, y: raw.y - dragStartRaw.y)
                let least = CGSize(width: min(1.0 / 3, 44 / max(1, geo.fit.width * zoom)), height: min(1.0 / 3, 44 / max(1, geo.fit.height * zoom)))
                draftCrop = g.isMove ? CropRule.moved(cropBase, by: d) : CropRule.resized(cropBase, grip: g, by: d, minSize: least)
            } else {
                draftCrop = CGRect(x: min(s.x, p.x), y: min(s.y, p.y), width: abs(p.x - s.x), height: abs(p.y - s.y))
            }
        }
    }

    private func ended(_ loc: CGPoint, _ geo: Geo) {
        defer { draft = nil; draftCrop = nil; mode = .draw; editBase = nil; moveBase = nil; cropGrip = nil; tapAgain = false; textAtBase = nil; endRest() }
        if panelOpen { return }
        let p = clamp(toNorm(loc, geo))
        let s = dragStartPoint
        // How far the finger travelled, in screen points.
        let sp = toScreen(s, geo), ep = toScreen(p, geo)
        let travelled = hypot(ep.x - sp.x, ep.y - sp.y)
        if mode != .draw {
            if mode == .move, tapAgain, hypot(loc.x - dragStartLoc.x, loc.y - dragStartLoc.y) < 8, let base = editBase, let i = selectedIndex, state.items[i].tool == .text {
                // A second tap on a selected text: change its words.
                state = base
                beginEdit(state.items[i])
            } else if let base = editBase, base != state { history.append(base); future = [] }
            return
        }
        let size = CGSize(width: geo.fit.width * zoom, height: geo.fit.height * zoom)
        switch tool {
        case .select: break
        case .arrow, .rectangle, .line, .hide:
            if travelled > 6 {
                var it = make(tool); it.a = s; it.b = p
                if tool == .arrow, straight { it.bend = 0 }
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
            textAt = p; typed = ""; editingID = nil; askText = true
        case .crop:
            guard let r = draftCrop else { break }
            if cropGrip != nil {
                let new: CGRect? = CropRule.isWhole(r) ? nil : r
                if new != state.crop { push(); state.crop = new }
            } else if r.width * size.width > 24, r.height * size.height > 24 { push(); state.crop = r }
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
        let t = selectedIndex.map { state.items[$0].tool } ?? tool
        if let i = selectedIndex, state.items[i].colour != c { push(); state.items[i].colour = c }
        colours[t] = c
        MarkPrefs.keep(colour: c, for: t)
    }
    private func setThickness(_ n: Int) {
        let t = selectedIndex.map { state.items[$0].tool } ?? tool
        if let i = selectedIndex, state.items[i].thickness != n { push(); state.items[i].thickness = n }
        sizes[t] = n
        MarkPrefs.keep(size: n, for: t)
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

    /// The picked text size S, M, L. A text whose size was set by dragging a corner has none picked (-1);
    /// picking one puts it back on that size.
    private var textSizeBinding: Binding<Int> {
        Binding(get: {
            if let i = selectedIndex { return state.items[i].textScale == nil ? state.items[i].textSize : -1 }
            return optTextSize
        }, set: { v in
            guard v >= 0 else { return }
            optTextSize = v
            if let i = selectedIndex, state.items[i].textSize != v || state.items[i].textScale != nil {
                push(); state.items[i].textSize = v; state.items[i].textScale = nil
            }
        })
    }

    // MARK: Typing a text

    /// Opens the typing box on a text that is already on the picture.
    private func beginEdit(_ it: MarkItem) {
        guard it.tool == .text else { return }
        selected = it.id
        typingBase = (state, history, future)
        typed = it.text; editingID = it.id; askText = true
    }

    private func endTyping() {
        typed = ""; editingID = nil; askText = false; textFocus = false; typingBase = nil
    }

    /// Cancel: a text that was being changed is as it was before, also its colour, box, bold and size.
    private func cancelTyping() {
        if let base = typingBase { state = base.state; history = base.history; future = base.future; if selectedIndex == nil { selected = nil } }
        endTyping()
    }

    /// Done: a new text goes on the picture; a changed text is one undo step; a text left empty is removed.
    private func commitText() {
        let t = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        if let id = editingID {
            if let i = state.items.firstIndex(where: { $0.id == id }) {
                if t.isEmpty { state.items.remove(at: i); selected = nil } else { state.items[i].text = t }
            }
            // Everything changed while the box was open (words, colour, box, bold, size) is ONE undo step.
            if let base = typingBase {
                history = base.history
                if base.state != state { history.append(base.state); future = [] } else { future = base.future }
            }
        } else if !t.isEmpty {
            var it = make(.text); it.a = textAt; it.text = t
            add(it)
        }
        endTyping()
    }

    /// Shown in place of the tools while words are typed: the words appear on the picture as they are typed,
    /// Return makes a new line, and the text's own choices stay in reach above the keyboard.
    private var textPanel: some View {
        let tint = MarkPalette.chrome(colour)
        return VStack(spacing: 6) {
            HStack(spacing: 8) {
                Button { cancelTyping() } label: { Label("Cancel", systemImage: "xmark") }
                    .buttonStyle(.bordered).tint(.secondary).controlSize(.small)
                    .keyboardShortcut(.escape, modifiers: [])
                    .accessibilityIdentifier("mark.text.cancel")
                Spacer(minLength: 4)
                Text(editingID == nil ? "New text" : "Change text").font(.subheadline.weight(.semibold)).foregroundStyle(tint).lineLimit(1)
                Spacer(minLength: 4)
                Button { commitText() } label: { Label("Done", systemImage: "checkmark").fontWeight(.semibold) }
                    .buttonStyle(.borderedProminent).tint(tint).foregroundStyle(MarkPalette.onChrome(colour)).controlSize(.small)
                    .keyboardShortcut(.return, modifiers: .command)
                    .accessibilityIdentifier("mark.text.done")
            }
            TextField("Type the words", text: $typed, axis: .vertical)
                .lineLimit(heightClass == .compact ? 1...2 : 1...5)
                .focused($textFocus)
                .font(.body)
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color(.secondarySystemGroupedBackground)))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(tint.opacity(0.7), lineWidth: 1.5))
                .accessibilityIdentifier("mark.text.field")
            if heightClass != .compact {
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 6) { textOptions } }
                colourRow(thickness: false)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(.bar)
        .onAppear { DispatchQueue.main.async { textFocus = true } }
    }

    // MARK: The note under the picture

    private func beginNote() {
        selected = nil
        noteTyped = state.note; askNote = true
    }

    /// Done: the note is kept with the picture (one undo step); an empty box takes the note away.
    private func commitNote() {
        let t = NoteBandRule.clean(noteTyped)
        if t != state.note { push(); state.note = t }
        endNote()
    }

    private func endNote() { noteTyped = ""; askNote = false; noteFocus = false }

    /// Shown in place of the tools while the note is typed.
    private var notePanel: some View {
        let low = heightClass == .compact
        return VStack(spacing: 6) {
            HStack(spacing: 8) {
                Button { endNote() } label: { Label("Cancel", systemImage: "xmark") }
                    .buttonStyle(.bordered).tint(.secondary).controlSize(.small)
                    .keyboardShortcut(.escape, modifiers: [])
                    .accessibilityIdentifier("mark.note.cancel")
                Spacer(minLength: 4)
                Label("Note under the picture", systemImage: "doc.text").font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.note).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Button { commitNote() } label: { Label("Done", systemImage: "checkmark").fontWeight(.semibold) }
                    .buttonStyle(.borderedProminent).tint(Palette.note).controlSize(.small)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(noteTyped.count > NoteBandRule.maxLength)     // too long: nothing is cut off, the box says so
                    .accessibilityIdentifier("mark.note.done")
            }
            TextField("What should the reader know or do?", text: $noteTyped, axis: .vertical)
                .lineLimit(low ? 1...2 : 2...6)
                .focused($noteFocus)
                .font(.body)
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color(.secondarySystemGroupedBackground)))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.note.opacity(0.7), lineWidth: 1.5))
                .accessibilityIdentifier("mark.note.field")
            if noteTyped.count > NoteBandRule.maxLength - 200 {
                // Near the limit the box says so; nothing is cut off unseen.
                Text(noteTyped.count > NoteBandRule.maxLength
                     ? "\(noteTyped.count - NoteBandRule.maxLength) letters too many. Shorten the note, then Done."
                     : "\(noteTyped.count) of \(NoteBandRule.maxLength) letters.")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Palette.waiting).frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("mark.note.count")
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(.bar)
        .onAppear { DispatchQueue.main.async { noteFocus = true } }
    }

    /// The note as it will be printed (paper and dark words, by day and by night); a tap changes it.
    @ViewBuilder private var notePreview: some View {
        if !state.note.isEmpty, heightClass != .compact {
            Button { beginNote() } label: {
                Text(state.note).font(.footnote).foregroundStyle(Color(uiColor: NoteBand.ink))
                    .lineLimit(2).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 7).fill(Color(uiColor: NoteBand.paper)))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Palette.note.opacity(0.6), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Note under the picture: \(state.note)")
            .accessibilityIdentifier("mark.note.preview")
        }
    }

    // MARK: Controls

    private var controls: some View {
        VStack(spacing: 6) {
            notePreview
            optionsRow
            if tool == .crop {
                HStack(spacing: 6) {
                    Button { if state.crop != nil { push(); state.crop = nil } } label: { Label("Whole picture", systemImage: "arrow.counterclockwise") }
                        .buttonStyle(.bordered).tint(MarkPalette.chrome(tool.defaultColour)).controlSize(.small)
                        .disabled(state.crop == nil).accessibilityIdentifier("mark.resetcrop")
                    Spacer()
                }
            } else if optionTool != .hide && (tool != .select || selectedIndex != nil) {
                colourRow(thickness: optionTool != .text)
            }
            toolsRow
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(.bar)
    }

    /// The seven colours and, for tools that have one, the three thicknesses.
    private func colourRow(thickness showThickness: Bool) -> some View {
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
            if showThickness {
                ForEach(0..<3, id: \.self) { t in
                    Button { setThickness(t) } label: {
                        Capsule().fill(MarkPalette.chrome(colour)).frame(width: 22, height: CGFloat(3 + t * 3))
                            .frame(width: 34, height: 30)
                            .background(RoundedRectangle(cornerRadius: 7).fill(t == thick ? Color.secondary.opacity(0.25) : Color.clear))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(["Thin", "Medium", "Thick"][t]).accessibilityIdentifier("mark.thickness.\(t)")
                    .accessibilityAddTraits(t == thick ? .isSelected : [])
                }
            }
        }
    }

    /// The tools. Every symbol sits in a box of the same height, so the words under them stand on one line.
    private var toolsRow: some View {
        HStack(spacing: 0) {
            ForEach(MarkTool.allCases) { t in
                Button { tool = t } label: {
                    VStack(spacing: 1) {
                        Image(systemName: t.symbol).font(.system(size: 18, weight: .medium))
                            .offset(y: t == .select ? -1.5 : 0)
                            .frame(height: 22)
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
                .accessibilityAddTraits(t == tool ? .isSelected : [])
            }
            Divider().frame(height: 30).padding(.trailing, 2)
            noteButton
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The note under the picture: a sheet of paper at the far right of the tools, apart from them by a thin line.
    /// It is not a tool, so it is never "the one in use"; with a note the paper is full and has a soft plum ground.
    private var noteButton: some View {
        let has = !state.note.isEmpty
        return Button { beginNote() } label: {
            Image(systemName: has ? "doc.text.fill" : "doc.text").font(.system(size: 22, weight: .medium))
                .foregroundStyle(Palette.note)
                .frame(width: 32).frame(maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 9).fill(Palette.note.opacity(has ? 0.18 : 0)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(has ? "Change the note under the picture" : "Add a note under the picture")
        .accessibilityIdentifier("mark.note")
    }

    /// What can be done with the selected mark (symbols only), then the choices of the current tool or selected mark.
    @ViewBuilder private var optionsRow: some View {
        let sel = selectedIndex
        let ot = optionTool
        let hasOpts = (tool != .select || sel != nil) && [.rectangle, .line, .text, .counter].contains(ot)
        if sel != nil || hasOpts {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    if let i = sel {
                        Button { duplicate() } label: { MarkSquareIcon(symbol: "plus.square.on.square", tint: MarkPalette.colours[4]) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Duplicate").accessibilityIdentifier("mark.duplicate")
                        Button { deleteSelected() } label: { MarkSquareIcon(symbol: "trash", tint: Palette.problem) }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove").accessibilityIdentifier("mark.delete")
                        if state.items[i].tool == .text {
                            Button { beginEdit(state.items[i]) } label: { MarkSquareIcon(symbol: "character.cursor.ibeam", tint: MarkPalette.chrome(colour)) }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Change the words").accessibilityIdentifier("mark.edittext")
                        }
                        if state.items[i].tool == .arrow {
                            Button { push(); state.items[i].bend = 0 } label: { Label("Straighten", systemImage: "arrow.up.right") }
                                .buttonStyle(.bordered).tint(Palette.waiting).controlSize(.small)
                                .disabled(abs(state.items[i].bend) < 0.0001)
                                .accessibilityIdentifier("mark.straighten")
                        }
                    }
                    if sel != nil && hasOpts { Divider().frame(height: 24).padding(.horizontal, 2) }
                    if hasOpts {
                        switch ot {
                        case .rectangle:
                            boxOptions
                        case .line:
                            lineOptions
                        case .counter:
                            counterOptions
                        default:
                            textOptions
                        }
                    }
                }
            }
        }
    }

    /// Box: outline or filled, square or rounded, each as two small drawn boxes. Each pair shows the other pair's
    /// choice too, so the cell in use always looks like the box that will be drawn.
    @ViewBuilder private var boxOptions: some View {
        let tint = MarkPalette.chrome(colour)
        let fill = optBinding(\.filled, $optFilled), round = optBinding(\.rounded, $optRounded)
        MarkSegments(count: 2, selected: fill.wrappedValue ? 1 : 0, tint: tint, names: ["Outline", "Filled"], id: "mark.opt.fill",
                     pick: { fill.wrappedValue = $0 == 1 }) { i, on in
            MarkBoxSample(filled: i == 1, rounded: round.wrappedValue, colour: on ? tint : Color.secondary)
        }
        MarkSegments(count: 2, selected: round.wrappedValue ? 1 : 0, tint: tint, names: ["Square corners", "Rounded corners"], id: "mark.opt.rounded",
                     pick: { round.wrappedValue = $0 == 1 }) { i, on in
            MarkBoxSample(filled: fill.wrappedValue, rounded: i == 1, colour: on ? tint : Color.secondary)
        }
    }

    /// Line: solid or dashed, and plain, dot or bar ends, each as a small drawn line.
    @ViewBuilder private var lineOptions: some View {
        let tint = MarkPalette.chrome(colour)
        let dash = optBinding(\.dashed, $optDashed), cap = optBinding(\.cap, $optCap)
        MarkSegments(count: 2, selected: dash.wrappedValue ? 1 : 0, tint: tint, names: ["Solid line", "Dashed line"], id: "mark.opt.dashed",
                     pick: { dash.wrappedValue = $0 == 1 }) { i, on in
            MarkLineSample(dashed: i == 1, cap: 0, colour: on ? tint : Color.secondary)
        }
        MarkSegments(count: 3, selected: min(2, max(0, cap.wrappedValue)), tint: tint, names: ["Plain ends", "Dot ends", "Bar ends"], id: "mark.opt.cap",
                     pick: { cap.wrappedValue = $0 }) { i, on in
            MarkLineSample(dashed: dash.wrappedValue, cap: i, colour: on ? tint : Color.secondary)
        }
    }

    /// Text: Box and Bold as two symbols that are full colour when on, then the five sizes.
    @ViewBuilder private var textOptions: some View {
        Toggle(isOn: optBinding(\.box, $optBox)) { Image(systemName: optBinding(\.box, $optBox).wrappedValue ? "rectangle.fill" : "rectangle") }
            .toggleStyle(MarkIconToggle(tint: MarkPalette.chrome(colour), ink: MarkPalette.onChrome(colour)))
            .accessibilityLabel("Box behind the words").accessibilityIdentifier("mark.opt.box")
        Toggle(isOn: optBinding(\.bold, $optBold)) { Image(systemName: "bold") }
            .toggleStyle(MarkIconToggle(tint: MarkPalette.chrome(colour), ink: MarkPalette.onChrome(colour)))
            .accessibilityLabel("Bold").accessibilityIdentifier("mark.opt.bold")
        Picker("Size", selection: textSizeBinding) {
            ForEach(MarkPalette.textOrder, id: \.index) { Text($0.name).tag($0.index) }
        }
        .pickerStyle(.segmented).frame(width: 210).accessibilityIdentifier("mark.opt.size")
    }

    /// Number: numbers or letters as two round signs, and the one the next tap begins with.
    @ViewBuilder private var counterOptions: some View {
        HStack(spacing: 2) {
            ForEach([false, true], id: \.self) { l in
                let on = letters == l
                Button { letters = l } label: {
                    // The one in use looks like the mark it makes: a full circle in the tool's colour.
                    Image(systemName: (l ? "a.circle" : "1.circle") + (on ? ".fill" : ""))
                        .font(.system(size: 23, weight: .medium))
                        .symbolRenderingMode(on ? .palette : .monochrome)
                        .foregroundStyle(on ? MarkPalette.onChrome(colour) : Color.secondary, MarkPalette.chrome(colour))
                        .frame(width: 42, height: 28)
                        .background(RoundedRectangle(cornerRadius: 7).fill(on ? MarkPalette.chrome(colour).opacity(0.18) : Color.clear))
                        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(MarkPalette.chrome(colour).opacity(on ? 0.9 : 0), lineWidth: 1.5))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(l ? "Letters A B C" : "Numbers 1 2 3")
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier(l ? "mark.letters" : "mark.numbers")
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 9).fill(Color(.tertiarySystemFill)))
        Menu {
            ForEach(1...20, id: \.self) { n in Button(MarkDrawing.label(index: 0, start: n, letters: letters)) { start = n } }
        } label: {
            HStack(spacing: 5) {
                Text("Starts at").font(.subheadline).foregroundStyle(Color.primary)
                Text(MarkDrawing.label(index: 0, start: start, letters: letters)).font(.footnote.weight(.bold))
                    .foregroundStyle(MarkPalette.onChrome(colour))
                    .frame(minWidth: 24, minHeight: 24)
                    .background(Circle().fill(MarkPalette.chrome(colour)))
            }
            .padding(.leading, 9).padding(.trailing, 5).frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color(.tertiarySystemFill)))
        }
        .accessibilityIdentifier("mark.start")
    }

    // MARK: Open and finish

    private func load() {
        guard image == nil else { return }
        if let u = MarkImage.load(source.url, maxSide: displayMaxSide, maxPixels: nil) {
            image = u
            mosaic = MosaicGrid(u)
            if let s = initialState { state = s }
            #if DEBUG
            // Pictures and screen tests: -hoDemoSelect selects the arrow, -hoSelect <tool> the first mark of that tool,
            // -hoTool <tool> picks a tool, -hoDemoType opens the typing box with two lines, -hoDemoCrop sets a crop frame.
            let args = ProcessInfo.processInfo.arguments
            func after(_ flag: String) -> String? { args.firstIndex(of: flag).flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil } }
            if let t = after("-hoTool").flatMap(MarkTool.init(rawValue:)) { tool = t }
            if args.contains("-hoDemoCrop") { tool = .crop; state.crop = CGRect(x: 0.08, y: 0.12, width: 0.84, height: 0.5) }
            let pick = args.contains("-hoDemoSelect") ? MarkTool.arrow : after("-hoSelect").flatMap(MarkTool.init(rawValue:))
            if let pick, let a = state.items.first(where: { $0.tool == pick }) {
                tool = .select
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { selected = a.id }
            }
            if args.contains("-hoDemoNote") { state.note = "Why is the total 161.30?\nThe three rows add up to 141.40, so where do the other 19.90 come from?" }
            if args.contains("-hoDemoNoteType") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { beginNote(); noteTyped = "Why is the total 161.30?" }
            }
            if args.contains("-hoDemoRender") {
                // Pictures only: the finished picture is written into the app's own Documents, to look at the band.
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    if let out = rendered(), let d = out.pngData() {
                        try? d.write(to: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("render.png"))
                    }
                }
            }
            if args.contains("-hoDemoType") {
                tool = .text
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { textAt = CGPoint(x: 0.1, y: 0.5); typed = "Check this price\nbefore paying"; askText = true }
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
        // The note is a band under the finished picture (after the crop), inside the Beautify card.
        if !state.note.isEmpty { out = NoteBand.apply(out, note: state.note) }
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

/// A round header button that is only a symbol (Undo, Redo, More): soft indigo circle, grey when there is nothing to do.
/// A row of small drawn cells of which one is in use (in place of words): that one has the tool's colour around it
/// and a soft ground of it. As high as a segmented control (32 points), each cell 42 wide.
struct MarkSegments<Cell: View>: View {
    let count: Int
    let selected: Int
    let tint: Color
    let names: [String]
    let id: String
    let pick: (Int) -> Void
    @ViewBuilder let cell: (Int, Bool) -> Cell

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { i in
                let on = i == selected
                Button { pick(i) } label: {
                    cell(i, on)
                        .frame(width: 42, height: 28)
                        .background(RoundedRectangle(cornerRadius: 7).fill(on ? tint.opacity(0.18) : Color.clear))
                        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(tint.opacity(on ? 0.9 : 0), lineWidth: 1.5))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(names[i])
                .accessibilityAddTraits(on ? .isSelected : [])
                .accessibilityIdentifier("\(id).\(i)")
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 9).fill(Color(.tertiarySystemFill)))
    }
}

/// A small drawn box: outline or filled, square or rounded.
struct MarkBoxSample: View {
    let filled: Bool
    let rounded: Bool
    let colour: Color
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: rounded ? 6.5 : 0.5, style: .continuous)
        Group {
            if filled { shape.fill(colour) } else { shape.strokeBorder(colour, lineWidth: 2.4) }
        }
        .frame(width: 27, height: 18)
    }
}

/// A small drawn line: solid or dashed, with plain, dot or bar ends (as the Line tool draws them, at both ends).
struct MarkLineSample: View {
    let dashed: Bool
    let cap: Int
    let colour: Color
    var body: some View {
        Canvas { ctx, size in
            let y = size.height / 2, w: CGFloat = 2.6
            let a = CGPoint(x: 5, y: y), b = CGPoint(x: size.width - 5, y: y)
            var p = Path(); p.move(to: a); p.addLine(to: b)
            ctx.stroke(p, with: .color(colour), style: StrokeStyle(lineWidth: w, lineCap: dashed ? .butt : .round, dash: dashed ? [4.5, 3.5] : []))
            guard cap != 0 else { return }
            for e in [a, b] {
                if cap == 1 {
                    ctx.fill(Path(ellipseIn: CGRect(x: e.x - 4.5, y: e.y - 4.5, width: 9, height: 9)), with: .color(colour))
                } else {
                    var bar = Path(); bar.move(to: CGPoint(x: e.x, y: y - 6.5)); bar.addLine(to: CGPoint(x: e.x, y: y + 6.5))
                    ctx.stroke(bar, with: .color(colour), style: StrokeStyle(lineWidth: w, lineCap: .round))
                }
            }
        }
        .frame(width: 32, height: 18)
    }
}

struct MarkRoundIcon: View {
    let symbol: String
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Image(systemName: symbol).font(.system(size: 20, weight: .semibold))
            .foregroundStyle(enabled ? Palette.guide : Color.secondary.opacity(0.55))
            .frame(width: 36, height: 36)
            .background(Circle().fill(enabled ? Palette.guide.opacity(0.15) : Color.secondary.opacity(0.10)))
            .contentShape(Circle())
    }
}

/// A small square button that is only a symbol (Duplicate, Remove, change the words of a text).
struct MarkSquareIcon: View {
    let symbol: String
    let tint: Color
    var body: some View {
        Image(systemName: symbol).font(.system(size: 20, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: 40, height: 32)
            .background(RoundedRectangle(cornerRadius: 8).fill(tint.opacity(0.15)))
            .contentShape(Rectangle())
    }
}

/// An on/off choice shown as one symbol: full colour when on, a grey outline when off.
struct MarkIconToggle: ToggleStyle {
    let tint: Color
    let ink: Color
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            configuration.label.font(.system(size: 20, weight: .semibold))
                .foregroundStyle(configuration.isOn ? ink : Color.secondary)
                .frame(width: 40, height: 32)
                .background(RoundedRectangle(cornerRadius: 8).fill(configuration.isOn ? tint : Color.clear))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.secondary.opacity(configuration.isOn ? 0 : 0.45), lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}

/// The Send buttons: a calm deep green that is the same by day and by night, a thin light edge, white marks.
struct MarkSendStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.white)
            .padding(.horizontal, 12).frame(height: 36)
            .background(Capsule().fill(LinearGradient(colors: [Color(red: 0.11, green: 0.44, blue: 0.30), Color(red: 0.05, green: 0.31, blue: 0.20)],
                                                      startPoint: .top, endPoint: .bottom)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
            .shadow(color: .black.opacity(0.22), radius: 2, y: 1)
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
            .contentShape(Capsule())
    }
}

import SwiftUI
import AppKit
import QuickMarkCore

extension Mark {
    /// The tool that made this mark (its options show in the bar when the mark is selected).
    var tool: Tool {
        switch kind {
        case .arrow: return .arrow
        case .rect: return focus != nil ? .focus : .rectangle
        case .line: return .line
        case .pen: return .pen
        case .text: return info ? .info : .text
        case .counter: return .counter
        case .hide: return .hide
        }
    }
}

struct Snapshot {
    var marks: [Mark]
    var crop: CGRect?
    var counter: CounterSequence
}

/// Everything the editor knows: the marks, the crop, the choices in the bar and the undo steps.
final class EditorState: ObservableObject {
    /// 0.41: a new picture opens with Numbers (Counter) picked; Arrow only when Counter is off the bar (was always Arrow).
    @Published var tool: Tool = Tool(rawValue: StartTool.name(counterOnBar: UserDefaults.standard.bool(forKey: AppSettings.barToolKey(.counter)))) ?? .arrow
    @Published var colours: [Tool: MarkColour] = Dictionary(uniqueKeysWithValues: Tool.allCases.map { ($0, AppSettings.colour(for: $0)) })
    /// 0.35: each tool keeps its own last size, remembered between pictures (was one size for all, back to Medium each picture).
    @Published var sizes: [Tool: Thickness] = Dictionary(uniqueKeysWithValues: Tool.allCases.map { ($0, ToolSize.load($0.rawValue, from: .standard)) })
    var thickness: Thickness {
        get { sizes[tool] ?? .medium }
        set { sizes[tool] = newValue; ToolSize.save(newValue, for: tool.rawValue, to: .standard) }
    }
    /// 0.27: fill tick and rounded tick are remembered between pictures; rounded starts on.
    @Published var rectFilled = UserDefaults.standard.bool(forKey: "rectFilled") { didSet { UserDefaults.standard.set(rectFilled, forKey: "rectFilled") } }
    @Published var rectRounded = UserDefaults.standard.object(forKey: "rectRounded") as? Bool ?? true { didSet { UserDefaults.standard.set(rectRounded, forKey: "rectRounded") } }
    /// 0.27: how strong the see-through fill is, 0–100 %; remembered.
    @Published var rectFillPercent: Double = UserDefaults.standard.object(forKey: "rectFillPercent") as? Double ?? 25 { didSet { UserDefaults.standard.set(rectFillPercent, forKey: "rectFillPercent") } }
    /// 0.26: radius for the next rounded box; remembered between pictures.
    @Published var rectCorner: Double = { let v = UserDefaults.standard.double(forKey: "rectCorner"); return v > 0 ? v : 12 }() {
        didSet { UserDefaults.standard.set(rectCorner, forKey: "rectCorner") }
    }
    private var lastCornerEdit: (id: UUID, at: Date)?
    /// 0.46: Line dashed + end caps are kept like the other choices (Settings › Tool defaults sets them too); before: every picture began plain.
    @Published var lineDashed = UserDefaults.standard.bool(forKey: "line.dashed") { didSet { UserDefaults.standard.set(lineDashed, forKey: "line.dashed") } }
    @Published var lineCap: LineCap = LineCap(rawValue: UserDefaults.standard.string(forKey: "line.cap") ?? "") ?? .none { didSet { UserDefaults.standard.set(lineCap.rawValue, forKey: "line.cap") } }
    // 0.43: the Text choices are kept for the next picture and after a restart (before: every picture began with M, Bold, no box).
    private static let savedText = TextChoices.load(from: .standard)
    @Published var textBox = savedText.box { didSet { saveText() } }
    @Published var textBold = savedText.bold { didSet { saveText() } }
    @Published var textFollows = savedText.follows { didSet { saveText() } }
    @Published var textSize: TextSize = TextSize(rawValue: savedText.size) ?? .medium { didSet { saveText() } }
    @Published var textOutline = savedText.outline { didSet { saveText() } }
    private func saveText() {
        var c = TextChoices(); c.box = textBox; c.bold = textBold; c.follows = textFollows; c.size = textSize.rawValue; c.outline = textOutline
        c.save(to: .standard)
    }
    /// 0.43: words typed before, newest first (Recent in the Text options).
    @Published var recentWords: [String] = UserDefaults.standard.stringArray(forKey: RecentWords.key) ?? [] {
        didSet { UserDefaults.standard.set(recentWords, forKey: RecentWords.key) }
    }
    /// 0.43: words picked from Recent while no text box is open: the next click with Text puts them there.
    @Published var armedWords: String?
    /// Set by the picture: puts words into the open text box; false when none is open.
    var onInsertWords: ((String) -> Bool)?
    /// Set by the picture: the turn for new text changed (the open box follows).
    var onTextAngle: (() -> Void)?
    func useRecent(_ w: String) {
        if onInsertWords?(w) == true { return }
        if tool != .text { select(.text) }
        selection = nil
        armedWords = w
    }
    /// 0.43: Pen draws a see-through Marker when this is on; the Marker keeps its own colour (yellow at first).
    @Published var penMarker = UserDefaults.standard.bool(forKey: "pen.marker") { didSet { UserDefaults.standard.set(penMarker, forKey: "pen.marker") } }
    @Published var markerColour: MarkColour = MarkColour(rawValue: UserDefaults.standard.string(forKey: "marker.colour") ?? "") ?? .yellow {
        didSet { UserDefaults.standard.set(markerColour.rawValue, forKey: "marker.colour") }
    }
    /// 0.43: how Hide works (mosaic, blur, solid) and what Focus does (spotlight, magnifier); both remembered.
    @Published var hideStyle: HideStyle = HideStyle(rawValue: UserDefaults.standard.string(forKey: "hide.style") ?? "") ?? .mosaic {
        didSet { UserDefaults.standard.set(hideStyle.rawValue, forKey: "hide.style") }
    }
    @Published var focusKind: FocusKind = FocusKind(rawValue: UserDefaults.standard.string(forKey: "focus.kind") ?? "") ?? .spotlight {
        didSet { UserDefaults.standard.set(focusKind.rawValue, forKey: "focus.kind") }
    }
    /// 0.43: Counter puts a tick or a cross instead of the next number (not remembered: numbers again each picture).
    @Published var stamp: StampKind = .numbers
    /// The Counter is putting ticks or crosses, or a tick or cross is selected: no colour choice then.
    var stampInUse: Bool {
        if let m = selectedMark, case .counter(_, let l, _) = m.kind { return l == StampKind.tick.label || l == StampKind.cross.label }
        return selection == nil && barTool == .counter && stamp.isStamp
    }
    /// 0.42: how far new text is turned, in degrees (15° steps); starts straight with every picture.
    @Published var textAngle: Double = 0
    @Published var counter = CounterSequence()

    @Published var marks: [Mark] = []
    @Published var crop: CGRect?
    @Published var selection: UUID?
    @Published private(set) var undoCount = 0
    @Published private(set) var redoCount = 0
    /// The name of the style set last put on (shown in the bar).
    @Published var styleName: String?
    /// The finished picture sits on a calm background with rounded corners and a shadow.
    @Published var beautify = UserDefaults.standard.bool(forKey: "beautify") { didSet { UserDefaults.standard.set(beautify, forKey: "beautify") } }
    /// The zoom the canvas shows (1 = whole picture).
    @Published var zoomShown: CGFloat = 1
    /// After Done the window stays open; the next Esc closes it.
    @Published var finished = false
    /// True for two seconds right after Copy: the Copy button is green with a tick only then.
    @Published var justCopied = false
    var copiedRound = 0

    private var undoStack: [Snapshot] = []
    private var redoStack: [Snapshot] = []

    var onToolChange: () -> Void = {}
    var onUndo: () -> Void = {}
    var onRedo: () -> Void = {}
    var onCancel: () -> Void = {}
    var onDone: () -> Void = {}
    var onSend: () -> Void = {}
    var onSave: () -> Void = {}
    var onSendPhotos: () -> Void = {}
    var onQuickSend: () -> Void = {}
    var onSetZoom: (CGFloat) -> Void = { _ in }
    var onSettings: () -> Void = {}
    var onPin: () -> Void = {}
    var onResetBarPlace: () -> Void = {}
    var dragPayload: () -> (png: Data, name: String)? = { nil }

    var canUndo: Bool { undoCount > 0 }
    var canRedo: Bool { redoCount > 0 }

    func select(_ t: Tool) {
        selection = nil
        if t != .text { armedWords = nil }
        tool = t
        onToolChange()
    }

    // MARK: Undo

    private var snapshot: Snapshot { Snapshot(marks: marks, crop: crop, counter: counter) }
    /// Call before every change the user can undo.
    /// 0.24: goes up with every change, undo and redo — never repeats, so "changed since the last copy" is exact.
    private(set) var changeCount = 0 { didSet { onChanged?() } }
    /// 0.25.2: the editor keeps the clipboard up to date after each change.
    var onChanged: (() -> Void)?
    func checkpoint() {
        changeCount += 1
        undoStack.append(snapshot)
        if undoStack.count > 200 { undoStack.removeFirst() }
        redoStack.removeAll()
        sync()
    }
    /// A change that belongs to the last undo step (slider drags): still counts as a change, so the clipboard follows.
    func touchWithoutUndo() { changeCount += 1 }
    func undo() {
        guard let s = undoStack.popLast() else { return }
        changeCount += 1
        redoStack.append(snapshot)
        restore(s)
    }
    func redo() {
        guard let s = redoStack.popLast() else { return }
        changeCount += 1
        undoStack.append(snapshot)
        restore(s)
    }
    private func restore(_ s: Snapshot) {
        marks = s.marks; crop = s.crop; counter = s.counter
        if let sel = selection, !marks.contains(where: { $0.id == sel }) { selection = nil }
        sync()
    }
    private func sync() { undoCount = undoStack.count; redoCount = redoStack.count }

    // MARK: Marks

    func add(_ m: Mark) { checkpoint(); marks.append(m) }
    var selectedMark: Mark? { selection.flatMap { id in marks.first { $0.id == id } } }
    func editSelected(_ f: (inout Mark) -> Void) {
        guard let id = selection, let i = marks.firstIndex(where: { $0.id == id }) else { return }
        checkpoint()
        f(&marks[i])
    }
    /// A copy of the selected mark, a little down and right, and selected (⌘D).
    func duplicateSelected() {
        guard let m = selectedMark else { return }
        checkpoint()
        var c = m.moved(by: CGSize(width: 12, height: 12))
        c.id = UUID()
        marks.append(c)
        selection = c.id
    }

    /// The selected arrow made straight again.
    func straightenSelected() {
        editSelected { if case .arrow(let a, let b, _) = $0.kind { $0.kind = .arrow(a, b, bend: 0) } }
    }

    func removeSelected() {
        guard let id = selection else { return }
        checkpoint()
        marks.removeAll { $0.id == id }
        selection = nil
    }

    /// The tool whose options the bar shows: the selected mark's, or the current tool's.
    var barTool: Tool { tool == .select ? (selectedMark?.tool ?? .select) : tool }

    var colour: MarkColour {
        if tool == .pen && penMarker { return markerColour }
        return colours[tool] ?? tool.defaultColour
    }

    func chosenColour(for t: Tool) -> NSColor? {
        if tool == .select, let m = selectedMark { return m.colour }
        if t == .pen && penMarker { return markerColour.ns }
        return (colours[t] ?? t.defaultColour).ns
    }

    func setColour(_ c: MarkColour) {
        if tool == .select {
            if selection != nil { editSelected { $0.colour = c.ns } }
        } else if tool == .pen && penMarker {
            markerColour = c
        } else {
            colours[tool] = c
            AppSettings.setColour(c, for: tool)
        }
    }

    func setThickness(_ t: Thickness) {
        guard tool == .select, selection != nil else { thickness = t; return }
        let i = Thickness.allCases.firstIndex(of: t) ?? 1
        editSelected {
            // 0.33: for a numbered circle the size is its radius, not a line width.
            if case .counter(let c, let l, _) = $0.kind { $0.kind = .counter(centre: c, label: l, radius: CGFloat(CounterSize.radius(i))) }
            else if $0.marker { $0.width = CGFloat(MarkerRule.width(penPoints: t.points)) }   // 0.43: a Marker is 4 × as wide
            else { $0.width = CGFloat(t.points) }
        }
    }
    var shownThickness: Thickness {
        if tool == .select, let m = selectedMark, case .counter(_, _, let r) = m.kind { return Thickness.allCases[CounterSize.nearestIndex(radius: Double(r))] }
        if tool == .select, let m = selectedMark {
            let w = Double(m.width) / (m.marker ? MarkerRule.width(penPoints: 1) : 1)
            return Thickness.allCases.min { abs($0.points - w) < abs($1.points - w) } ?? .medium
        }
        return thickness
    }

    // MARK: Option bindings (they change the selected mark, or the default for the next one)

    private func b<T>(_ get: @escaping () -> T, _ set: @escaping (T) -> Void) -> Binding<T> { Binding(get: get, set: set) }

    var filledB: Binding<Bool> {
        b({ if let m = self.selectedMark, case .rect(_, let f, _) = m.kind { return f }; return self.rectFilled }, { v in
            if self.selection == nil { self.rectFilled = v }
            self.editSelected { if case .rect(let r, _, let ro) = $0.kind { $0.kind = .rect(r, filled: v, rounded: ro) } } })
    }
    var roundedB: Binding<Bool> {
        b({ if let m = self.selectedMark, case .rect(_, _, let ro) = m.kind { return ro }; return self.rectRounded }, { v in
            if self.selection == nil { self.rectRounded = v }
            self.editSelected { if case .rect(let r, let f, _) = $0.kind { $0.kind = .rect(r, filled: f, rounded: v) } } })
    }
    /// 0.26: the corner radius. One slider drag = one undo step.
    var cornerB: Binding<Double> {
        b({ if let m = self.selectedMark, case .rect = m.kind { return Double(m.corner) }; return self.rectCorner }, { v in
            self.rectCorner = v
            guard let id = self.selection, let i = self.marks.firstIndex(where: { $0.id == id }), case .rect = self.marks[i].kind else { return }
            if let l = self.lastCornerEdit, l.id == id, Date().timeIntervalSince(l.at) < 0.8 { self.touchWithoutUndo() } else { self.checkpoint() }
            self.lastCornerEdit = (id, Date())
            self.marks[i].corner = CGFloat(v) })
    }
    /// 0.27: fill strength in %. One slider drag = one undo step.
    var fillB: Binding<Double> {
        b({ if let m = self.selectedMark, case .rect = m.kind { return Double(m.fill * 100) }; return self.rectFillPercent }, { v in
            self.rectFillPercent = v
            guard let id = self.selection, let i = self.marks.firstIndex(where: { $0.id == id }), case .rect = self.marks[i].kind else { return }
            if let l = self.lastCornerEdit, l.id == id, Date().timeIntervalSince(l.at) < 0.8 { self.touchWithoutUndo() } else { self.checkpoint() }
            self.lastCornerEdit = (id, Date())
            self.marks[i].fill = CGFloat(v / 100) })
    }
    var dashedB: Binding<Bool> {
        b({ if let m = self.selectedMark, case .line(_, _, let d, _) = m.kind { return d }; return self.lineDashed }, { v in
            if self.selection == nil { self.lineDashed = v }
            self.editSelected { if case .line(let a, let bb, _, let c) = $0.kind { $0.kind = .line(a, bb, dashed: v, cap: c) } } })
    }
    var capB: Binding<LineCap> {
        b({ if let m = self.selectedMark, case .line(_, _, _, let c) = m.kind { return c }; return self.lineCap }, { v in
            if self.selection == nil { self.lineCap = v }
            self.editSelected { if case .line(let a, let bb, let d, _) = $0.kind { $0.kind = .line(a, bb, dashed: d, cap: v) } } })
    }
    var boxB: Binding<Bool> {
        b({ if let m = self.selectedMark, case .text(_, _, _, _, let bx) = m.kind { return bx }; return self.textBox }, { v in
            if self.selection == nil { self.textBox = v }
            self.editSelected { if case .text(let o, let s, let sz, let bo, _) = $0.kind { $0.kind = .text(origin: o, s, size: sz, bold: bo, box: v) } } })
    }
    /// 0.42: the turn shown in the bar — the selected text's, or the one for the next text.
    var shownTextAngle: Double {
        if let m = selectedMark, m.canRotate { return TextTurn.snapped(Double(m.angle) * 180 / .pi) }
        return textAngle
    }
    /// 0.42: turns the selected text (or the next text) one 15° step; +1 = clockwise.
    func turnText(by steps: Int) {
        if let m = selectedMark, m.canRotate || m.info {   // 0.43: boxes too
            guard m.canRotate else { NSSound.beep(); return }   // an Info box keeps straight so its line meets it
            let a = TextTurn.turned(Double(m.angle) * 180 / .pi, by: steps)
            editSelected { $0.angle = CGFloat(a * .pi / 180) }
            onTextAngle?()   // 0.44: a text being changed in place turns its open box at once
        } else if selection == nil {
            textAngle = TextTurn.turned(textAngle, by: steps)
            onTextAngle?()
        } else {
            NSSound.beep()   // a mark that is not text is selected: nothing to turn
        }
    }
    /// 0.43: Outline for the next text, or the selected one.
    var outlineB: Binding<Bool> {
        b({ if let m = self.selectedMark, case .text = m.kind { return m.outline }; return self.textOutline }, { v in
            if self.selection == nil { self.textOutline = v }
            self.editSelected { if case .text = $0.kind { $0.outline = v } } })
    }
    /// 0.43: Pen or Marker for the next stroke, or the selected one (its width follows: × 4 or ÷ 4).
    var markerB: Binding<Bool> {
        b({ if let m = self.selectedMark, case .pen = m.kind { return m.marker }; return self.penMarker }, { v in
            if self.selection == nil { self.penMarker = v; return }
            self.editSelected { m in
                guard case .pen = m.kind, m.marker != v else { return }
                m.marker = v
                m.width = v ? CGFloat(MarkerRule.width(penPoints: Double(m.width))) : m.width / CGFloat(MarkerRule.width(penPoints: 1))
                // 0.44: the stroke keeps its own colour both ways (before, Marker took the Marker colour and Pen took Pen's).
            } })
    }
    /// 0.43: Spotlight or Magnifier for the next Focus mark, or the selected one.
    var focusB: Binding<FocusKind> {
        b({ if let m = self.selectedMark, let f = m.focus { return f }; return self.focusKind }, { v in
            if self.selection == nil { self.focusKind = v }
            self.editSelected { if $0.focus != nil { $0.focus = v } } })
    }
    /// 0.43: Mosaic, Blur or Solid for the next Hide, or the selected one.
    var hideB: Binding<HideStyle> {
        b({ if let m = self.selectedMark, case .hide = m.kind { return m.hideStyle }; return self.hideStyle }, { v in
            if self.selection == nil { self.hideStyle = v }
            self.editSelected { if case .hide = $0.kind { $0.hideStyle = v } } })
    }
    var boldB: Binding<Bool> {
        b({ if let m = self.selectedMark, case .text(_, _, _, let bo, _) = m.kind { return bo }; return self.textBold }, { v in
            if self.selection == nil { self.textBold = v }
            self.editSelected { if case .text(let o, let s, let sz, _, let bx) = $0.kind { $0.kind = .text(origin: o, s, size: sz, bold: v, box: bx) } } })
    }
}

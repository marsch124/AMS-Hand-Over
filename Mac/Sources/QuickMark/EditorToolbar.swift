import SwiftUI
import AppKit
import QuickMarkCore

/// The small button you drag the finished picture out of the window with (into Mail, Notes, Slack …).
struct DragOutChip: NSViewRepresentable {
    let payload: () -> (png: Data, name: String)?
    func makeNSView(context: Context) -> DragSourceView { let v = DragSourceView(); v.payload = payload; return v }
    func updateNSView(_ v: DragSourceView, context: Context) { v.payload = payload }
}

final class DragSourceView: NSView, NSDraggingSource {
    var payload: () -> (png: Data, name: String)? = { nil }
    override var intrinsicContentSize: NSSize { NSSize(width: 30, height: 22) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }

    /// A symbol only (a picture under a hand), on the same calm ground as the other buttons of the row.
    override func draw(_ dirtyRect: NSRect) {
        NSColor.labelColor.withAlphaComponent(0.08).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 5, yRadius: 5).fill()
        guard let img = NSImage(systemSymbolName: "rectangle.and.hand.point.up.left", accessibilityDescription: "Drag picture")?
            .withSymbolConfiguration(.init(pointSize: 13, weight: .regular)) else { return }
        let tinted = img.copy() as! NSImage
        tinted.lockFocus(); NSColor.labelColor.set(); NSRect(origin: .zero, size: tinted.size).fill(using: .sourceAtop); tinted.unlockFocus()
        tinted.draw(at: NSPoint(x: (bounds.width - tinted.size.width) / 2, y: (bounds.height - tinted.size.height) / 2), from: .zero, operation: .sourceOver, fraction: 1)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let p = payload() else { NSSound.beep(); return }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("QuickMarkDrag", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(p.name)
        try? p.png.write(to: url)
        let item = NSPasteboardItem()
        item.setString(url.absoluteString, forType: .fileURL)
        item.setData(p.png, forType: .png)
        let dragItem = NSDraggingItem(pasteboardWriter: item)
        if let img = NSImage(data: p.png) {
            let k = min(1, 160 / max(img.size.width, img.size.height))
            let sz = NSSize(width: img.size.width * k, height: img.size.height * k)
            dragItem.setDraggingFrame(NSRect(origin: NSPoint(x: -sz.width / 2 + bounds.midX, y: -sz.height / 2 + bounds.midY), size: sz), contents: img)
        }
        beginDraggingSession(with: [dragItem], event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }
}

/// The handle at the left end of the bar: drag it to put the bar where you want it; a double-click puts it back under the picture.
final class GripView: NSView {
    var onReset: () -> Void = {}
    override var intrinsicContentSize: NSSize { NSSize(width: 12, height: 40) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { onReset(); return }
        guard let w = window else { return }
        let before = w.frame.origin
        w.performDrag(with: event)          // returns when the button is let go
        if w.frame.origin != before { AppSettings.barPlace = w.frame.origin }   // only a drag by hand is remembered
    }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.secondaryLabelColor.setFill()
        let cols: [CGFloat] = [bounds.midX - 2.5, bounds.midX + 2.5]
        for row in 0..<4 {
            let y = bounds.midY - 7.5 + CGFloat(row) * 5
            for x in cols { NSBezierPath(ovalIn: NSRect(x: x - 1.1, y: y - 1.1, width: 2.2, height: 2.2)).fill() }
        }
    }
}

struct Grip: NSViewRepresentable {
    let onReset: () -> Void
    func makeNSView(context: Context) -> GripView { let v = GripView(); v.onReset = onReset; return v }
    func updateNSView(_ v: GripView, context: Context) { v.onReset = onReset }
}

struct ToolbarView: View {
    @ObservedObject var state: EditorState
    @AppStorage(AppSettings.barKeysKey) private var showKeys = true
    @AppStorage("barButton.send") private var bSend = true
    @AppStorage("barButton.photos") private var bPhotos = true
    @AppStorage("barButton.quickSend") private var bQuick = true
    @AppStorage("barButton.drag") private var bDrag = true
    @AppStorage("barButton.beautify") private var bBeautify = true
    @AppStorage("barButton.style") private var bStyle = true
    @AppStorage("barButton.settings") private var bSettings = true
    @AppStorage("barButton.pin") private var bPin = true
    @AppStorage("barTool.pan") private var tPan = true
    @AppStorage("barTool.zoom") private var tZoom = true
    @AppStorage("barTool.arrow") private var tArrow = true
    @AppStorage("barTool.rectangle") private var tRectangle = true
    @AppStorage("barTool.line") private var tLine = true
    @AppStorage("barTool.pen") private var tPen = true
    @AppStorage("barTool.text") private var tText = true
    @AppStorage("barTool.info") private var tInfo = true
    @AppStorage("barTool.counter") private var tCounter = true
    @AppStorage("barTool.crop") private var tCrop = true
    @AppStorage("barTool.hide") private var tHide = true
    @AppStorage("barTool.focus") private var tFocus = true

    /// The tools that show in the top row: Select always, the others when their switch in Settings is on.
    private var shownTools: [Tool] {
        let on: [Tool: Bool] = [.pan: tPan, .zoom: tZoom, .arrow: tArrow, .rectangle: tRectangle, .line: tLine, .pen: tPen,
                                .text: tText, .info: tInfo, .counter: tCounter, .crop: tCrop, .hide: tHide, .focus: tFocus]
        return Tool.allCases.filter { $0 == .select || on[$0] == true }
    }
    /// The bottom-row buttons that show, with the length of each one's grey key (for the width of the bar).
    private var shownButtonKeys: [Int] {
        var k: [Int] = []
        if bSend { k.append(2) }; if bPhotos { k.append(3) }; if bQuick { k.append(3) }; k.append(2)  // Save always shows (0.29)
        if bDrag { k.append(0) }; if bBeautify { k.append(2) }; if bStyle { k.append(0) }; if bPin { k.append(2) }; if bSettings { k.append(2) }
        return k
    }
    /// The bar's width in points: the wider of its two rows (`BarWidth` in the Core package). It follows the grey keys,
    /// the shown tools and the shown buttons at once.
    private var barWidth: CGFloat {
        CGFloat(BarWidth.width(showKeys: showKeys, toolCount: shownTools.count, buttonKeyChars: shownButtonKeys))
    }

    /// A filled dot in a drawing colour, for the colour button and its list.
    private static func dot(_ c: NSColor, size: CGFloat = 13) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { r in
            c.setFill(); NSBezierPath(ovalIn: r.insetBy(dx: 0.5, dy: 0.5)).fill()
            NSColor.labelColor.withAlphaComponent(0.6).setStroke()
            let ring = NSBezierPath(ovalIn: r.insetBy(dx: 0.5, dy: 0.5)); ring.lineWidth = 1; ring.stroke()
            return true
        }
        img.isTemplate = false
        return img
    }

    /// A short line as thick as the choice, for the thickness button and its list.
    private static func lineImage(_ t: Thickness) -> NSImage {
        let h: CGFloat = t == .thin ? 1.5 : t == .medium ? 3.5 : 6
        let img = NSImage(size: NSSize(width: 20, height: 13), flipped: false) { r in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 1, y: (r.height - h) / 2, width: r.width - 2, height: h), xRadius: h / 2, yRadius: h / 2).fill()
            return true
        }
        img.isTemplate = true
        return img
    }

    /// 0.33: an outlined circle as big as the Counter size, for the size button and its list (his ask: a circle, not a line).
    static func circleImage(_ index: Int) -> NSImage {
        let d = CGFloat(CounterSize.signDiameter(index))
        let img = NSImage(size: NSSize(width: 20, height: 15), flipped: false) { r in
            NSColor.black.setStroke()
            let p = NSBezierPath(ovalIn: NSRect(x: (r.width - d) / 2, y: (r.height - d) / 2, width: d, height: d))
            p.lineWidth = 1.6; p.stroke()
            return true
        }
        img.isTemplate = true
        return img
    }

    /// The colour of the next mark (or of the selected one): one dot; a press lists the six colours.
    /// An AppKit menu, not a SwiftUI Menu: in this floating bar the SwiftUI list drew blank rows (his report, 8 Dec 2026).
    private var colourMenu: some View {
        let chosen = state.chosenColour(for: state.barTool)
        let now = MarkColour.allCases.first { $0.ns == chosen }
        return Button {
            BarMenu.pop(MarkColour.allCases.enumerated().map { i, c in
                BarMenu.Entry(title: c.name, key: "\(i + 1)", image: Self.dot(c.ns, size: 14), on: c == now) { state.setColour(c) }
            })
        } label: {
            HStack(spacing: 2) {
                Image(nsImage: Self.dot(chosen ?? NSColor.gray, size: 15))
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold)).foregroundStyle(.secondary)
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).fixedSize()
        .hoverTip("Colour: \(now?.name ?? "mixed")", key: "1 \u{2013} 6", "Press to choose another of the six colours, or press a number key.", id: "colour")
        .accessibilityLabel("Colour").accessibilityValue(now?.name ?? "mixed")
        .accessibilityIdentifier("colour-menu")
    }

    /// The thickness of the next mark (or of the selected one): one line symbol; a press lists the three.
    /// 0.33: for the Counter tool it is the circle size: circles instead of lines, Small / Medium / Large.
    private var thicknessMenu: some View {
        let counter = state.barTool == .counter
        let now = Thickness.allCases.firstIndex(of: state.shownThickness) ?? 1
        let name: (Int) -> String = { counter ? CounterSize.names[$0] : Thickness.allCases[$0].rawValue.capitalized }
        let image: (Int) -> NSImage = { counter ? Self.circleImage($0) : Self.lineImage(Thickness.allCases[$0]) }
        return Button {
            BarMenu.pop(Thickness.allCases.enumerated().map { i, t in
                BarMenu.Entry(title: name(i), key: "\(i + 7)", image: image(i), on: i == now) { state.setThickness(t) }
            })
        } label: {
            HStack(spacing: 2) {
                Image(nsImage: image(now))
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold)).foregroundStyle(.secondary)
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain).fixedSize()
        .hoverTip(counter ? "Circle size: \(name(now))" : "Thickness: \(name(now))", key: "7  8  9",
                  counter ? "Press to choose a Small, Medium or Large circle, or press 7, 8 or 9." : "Press to choose Thin, Medium or Thick, or press 7, 8 or 9.", id: "thickness")
        .accessibilityLabel(counter ? "Circle size" : "Thickness").accessibilityValue(name(now))
        .accessibilityIdentifier("thickness")
    }

    /// The key of a bottom-row button, small and grey after its name, like the tool letters in the top row.
    @ViewBuilder private func keyHint(_ key: String, onColour: Bool = false) -> some View {
        if showKeys {
            Text(key).font(.caption2).fixedSize()
                .foregroundStyle(onColour ? AnyShapeStyle(Color.white.opacity(0.75)) : AnyShapeStyle(.secondary))
        }
    }

    private func toolButton(_ t: Tool) -> some View {
        Button { state.select(t) } label: {
            HStack(spacing: 2) {
                Image(systemName: t.symbol).font(.body).frame(width: 18, height: 16)
                if showKeys { Text(t.key).font(.caption2).foregroundStyle(.secondary).fixedSize() }
            }
            .foregroundStyle(t.paletteColour)
            .padding(.horizontal, 4).padding(.vertical, 3)
            .contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 5).fill(state.tool == t ? t.paletteColour.opacity(0.18) : .clear))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(state.tool == t ? t.paletteColour : .clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .hoverTip(t.title, key: t.key, t.tip, id: "tool-\(t.rawValue)")
        .accessibilityLabel(t.title)
        .accessibilityIdentifier("tool-\(t.rawValue)")
    }

    @ViewBuilder private var options: some View {
        let t = state.barTool
        HStack(spacing: 7) {
            Text(t.title).font(.callout.weight(.semibold)).foregroundStyle(t.paletteColour).fixedSize()
                .accessibilityIdentifier("tool-name")
            if state.selection != nil {
                Text("Selected").font(.caption.weight(.semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill(t.paletteColour))
                    .fixedSize()
                    .accessibilityIdentifier("tool-selected")
                    .hoverTip("Selected", "These settings now change the mark you clicked. Click an empty spot to set them for the next mark again.", id: "tool-selected")
            }
            if t.hasColour && !state.stampInUse { colourMenu }   // 0.43: a tick is always green, a cross always red
            if t.hasThickness || t == .counter { thicknessMenu }
            switch t {
            case .rectangle:
                Toggle("See-through fill", isOn: state.filledB).accessibilityIdentifier("opt-fill")
                if state.filledB.wrappedValue {
                    Slider(value: state.fillB, in: 0...100).frame(width: 90).accessibilityIdentifier("opt-fill-strength")
                        .hoverTip("Fill strength", "Drag right for a stronger fill: 0 % is clear, 100 % is solid colour. Works on the selected box too.", id: "opt-fill-strength")
                    Text("\(Int(state.fillB.wrappedValue)) %").monospacedDigit().foregroundStyle(.secondary).frame(width: 40, alignment: .leading)
                }
                Toggle("Rounded corners", isOn: state.roundedB).accessibilityIdentifier("opt-rounded")
                if state.roundedB.wrappedValue {
                    Text("Corner").fixedSize()
                    Slider(value: state.cornerB, in: 2...80).frame(width: 110).accessibilityIdentifier("opt-corner")
                        .hoverTip("Corner size", "Drag right for rounder corners. Works on the selected box too.", id: "opt-corner")
                    Text("\(Int(state.cornerB.wrappedValue)) pt").monospacedDigit().foregroundStyle(.secondary).frame(width: 40, alignment: .leading)
                }
            case .line:
                Toggle("Dashed", isOn: state.dashedB).accessibilityIdentifier("opt-dashed")
                Text("Shift: 5° steps").foregroundStyle(.secondary)
                Text("Ends").fixedSize()
                Picker("Ends", selection: state.capB) {
                    Text("Plain").tag(LineCap.none); Text("Dot").tag(LineCap.dot); Text("Bar").tag(LineCap.bar)
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 130).accessibilityIdentifier("opt-caps")
            case .text:
                Toggle("Box", isOn: state.boxB).fixedSize().accessibilityIdentifier("opt-box")
                    .hoverTip("Background box", "A coloured box behind the text, so it reads on any picture.", id: "opt-box")
                Toggle("Outline", isOn: state.outlineB).fixedSize().accessibilityIdentifier("opt-outline")
                    .disabled(state.boxB.wrappedValue)
                    .hoverTip("Outline", "An edge round the letters, so the words read on any picture without a box.", id: "opt-outline")
                Toggle("Bold", isOn: state.boldB).fixedSize().accessibilityIdentifier("opt-bold")
                // 0.44.1: these two set the size of the NEXT text only (a selected text is resized with its handle), so they hide
                // while a text is selected — the bar then fits with "Selected", Turn and Recent (before: Recent was cut off).
                if state.selection == nil {
                    Toggle("Size follows picture", isOn: $state.textFollows).fixedSize().accessibilityIdentifier("opt-follow")
                        .hoverTip("Size follows picture", "Text gets bigger on a big picture and smaller on a small one.", id: "opt-follow")
                    Picker("", selection: $state.textSize) { ForEach(TextSize.allCases, id: \.self) { Text($0.letter).tag($0) } }
                        .pickerStyle(.segmented).labelsHidden().frame(width: 170).accessibilityIdentifier("opt-textsize")
                }
                turnButtons
                recentButton
            case .pen:
                Picker("", selection: state.markerB) { Text("Pen").tag(false); Text("Marker").tag(true) }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 120).accessibilityIdentifier("opt-marker")
                    .hoverTip("Pen or Marker", "Marker draws a wide see-through stroke over words, like a highlighter. It has its own colour.", id: "opt-marker")
            case .focus:
                Picker("", selection: state.focusB) { ForEach(FocusKind.allCases, id: \.self) { Text($0.title).tag($0) } }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 170).accessibilityIdentifier("opt-focus")
                Text(state.focusB.wrappedValue == .spotlight ? "Drag a frame; the rest gets darker." : "Drag from a spot to where the lens goes, or click the spot.").foregroundStyle(.secondary)
            case .info:
                Text("Drag from the thing to the box\u{2019}s place, then type.").foregroundStyle(.secondary)
                Picker("", selection: $state.textSize) { ForEach(TextSize.allCases, id: \.self) { Text($0.letter).tag($0) } }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 170).accessibilityIdentifier("opt-info-size")
            case .counter:
                if state.selection == nil { Picker("", selection: Binding(get: { state.stamp }, set: { v in
                    state.stamp = v
                    if v == .numbers { state.counter.style = .numbers }; if v == .letters { state.counter.style = .letters }
                })) {
                    Text("1 2 3").tag(StampKind.numbers); Text("A B C").tag(StampKind.letters)
                    Text("\u{2713} Tick").tag(StampKind.tick); Text("\u{2715} Cross").tag(StampKind.cross)
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 230).accessibilityIdentifier("opt-counterstyle")
                .hoverTip("Numbers or a stamp", "Tick puts a green tick, Cross a red cross, with each click; the numbers wait.", id: "opt-counterstyle") }
                if !state.stamp.isStamp { Stepper("Next: \(CounterSequence.label(state.counter.next, style: state.counter.style))",
                        value: Binding(get: { state.counter.next }, set: { state.counter.setStart($0) }), in: 1...999)
                    .accessibilityIdentifier("opt-counternext") }
            case .crop:
                Text("Drag on the picture; drag the edges to adjust.").foregroundStyle(.secondary)
                if state.crop != nil { Button("Reset crop") { state.checkpoint(); state.crop = nil }.accessibilityIdentifier("crop-reset") }
            case .arrow:
                if state.tool == .select, state.selection != nil {
                    Button("Straighten") { state.straightenSelected() }.accessibilityIdentifier("arrow-straighten")
                    Text("Drag the orange handle to bend it.").foregroundStyle(.secondary)
                } else {
                    Text("Hold Shift for a straight arrow in 5° steps.").foregroundStyle(.secondary)
                }
            case .select:
                Text("Click a mark; drag moves it; double-click a text to change it.").foregroundStyle(.secondary)
            case .hide:
                Picker("", selection: state.hideB) { ForEach(HideStyle.allCases, id: \.self) { Text($0.title).tag($0) } }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 180).accessibilityIdentifier("opt-hide-style")
                    .hoverTip("How to hide", "Mosaic: coarse blocks. Blur: soft and smooth. Solid: a black bar. Works on the selected spot too.", id: "opt-hide-style")
                Text("Drag over what should not be readable.").foregroundStyle(.secondary)
            case .pan:
                Text("Drag to move the picture (at normal size: the whole window). Space + drag works with every tool.").foregroundStyle(.secondary)
            case .zoom:
                Text("Click zooms in, Option-click zooms out; drag a frame to zoom to it.").foregroundStyle(.secondary)
            default: EmptyView()
            }
        }
        .font(.caption)
        .lineLimit(1)
        .toggleStyle(.checkbox)
        .controlSize(.small)
        .frame(height: 22)
    }

    /// 0.42: Turn ↺ 0° ↻ — 15° steps for the selected text or the next one; keys [ and ].
    private var turnButtons: some View {
        HStack(spacing: 3) {
            Text("Turn").fixedSize()
            Button { state.turnText(by: -1) } label: { HStack(spacing: 2) { Image(systemName: "arrow.counterclockwise"); keyHint("[") } }
                .buttonStyle(.borderless).accessibilityLabel("Turn left 15 degrees").accessibilityIdentifier("opt-turn-left")
                .hoverTip("Turn left", "Turns the text 15\u{00B0} anticlockwise. Works on the selected text too. Key [", id: "opt-turn-left")
            Text(TextTurn.label(state.shownTextAngle)).monospacedDigit().foregroundStyle(.secondary).frame(width: 34)
                .accessibilityIdentifier("opt-turn-angle")
            Button { state.turnText(by: 1) } label: { HStack(spacing: 2) { Image(systemName: "arrow.clockwise"); keyHint("]") } }
                .buttonStyle(.borderless).accessibilityLabel("Turn right 15 degrees").accessibilityIdentifier("opt-turn-right")
                .hoverTip("Turn right", "Turns the text 15\u{00B0} clockwise. Works on the selected text too. Key ]", id: "opt-turn-right")
        }
        .foregroundStyle(QMPalette.text)
        .fixedSize()
    }

    /// 0.43: Recent — words typed before; one press puts them in the open box, or at the next click.
    private var recentButton: some View {
        Button {
            let list = state.recentWords
            var entries = list.map { w in BarMenu.Entry(title: w.replacingOccurrences(of: "\n", with: " \u{00B7} "), key: "", image: NSImage(systemSymbolName: "text.quote", accessibilityDescription: nil) ?? NSImage(), on: false) { state.useRecent(w) } }
            if list.isEmpty { entries = [BarMenu.Entry(title: "Nothing typed yet", key: "", image: NSImage(), on: false) {}] }
            else { entries.append(BarMenu.Entry(title: "Remove all", key: "", image: NSImage(systemSymbolName: "xmark.circle", accessibilityDescription: nil) ?? NSImage(), on: false) { state.recentWords = [] }) }
            BarMenu.pop(entries)
        } label: {
            HStack(spacing: 2) { Image(systemName: "clock.arrow.circlepath"); Text(state.armedWords == nil ? "Recent" : "Click to place") }
        }
        .buttonStyle(.borderless).fixedSize().foregroundStyle(QMPalette.text)
        .accessibilityIdentifier("opt-recent")
        .hoverTip("Recent words", "Words you typed before. Pick one: it goes into the open text box, or where you click next.", id: "opt-recent")
    }

    private var styleMenu: some View {
        Menu {
            let sets = StyleSet.all()
            ForEach(sets) { s in Button(s.name) { state.apply(s) } }
            if !sets.isEmpty { Divider() }
            Button("Save current style as\u{2026}") { saveStyle() }
            if !sets.isEmpty {
                Menu("Remove") { ForEach(sets) { s in Button(s.name) { StyleSet.remove(s.name); if state.styleName == s.name { state.styleName = nil } } } }
            }
        } label: { Image(systemName: "paintpalette") }
        .menuStyle(.borderlessButton).fixedSize().foregroundStyle(QMPalette.pen)
        .accessibilityLabel("Style").accessibilityIdentifier("style-menu")
        .hoverTip(state.styleName.map { "Style: \($0)" } ?? "Style", "Saved colours and choices for a kind of job. Press to use, save or remove one.", id: "style")
    }

    private func saveStyle() {
        let a = NSAlert()
        a.messageText = "Save this style"
        a.informativeText = "The tool colours, the thickness and the options of the bar, under one name."
        let f = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        f.placeholderString = "Bug report"
        f.stringValue = state.styleName ?? ""
        a.accessoryView = f
        a.addButton(withTitle: "Save"); a.addButton(withTitle: "Cancel")
        a.window.initialFirstResponder = f
        guard a.runModal() == .alertFirstButtonReturn else { return }
        let name = f.stringValue.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        StyleSet.put(state.currentStyle(named: name))
        state.styleName = name
    }

    /// One button of the bottom row: its symbol and its grey key; the name and what it does show while the pointer rests on it.
    /// Its key is handled by the picture window (`EditorCanvas.performKeyEquivalent`), so it also works when the button is switched off.
    private func action(_ symbol: String, _ title: String, key: String, _ line: String, id: String, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            HStack(spacing: 3) { Image(systemName: symbol).frame(height: 15); keyHint(key) }
                .padding(.horizontal, 6).padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.08)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title).accessibilityIdentifier(id)
        .hoverTip(title, key: key, line, id: id)
    }

    /// Beautify is a switch: tinted and framed in the app's green while it is on, like the chosen tool in the top row.
    private var beautifyButton: some View {
        Button { state.beautify.toggle() } label: {
            HStack(spacing: 3) { Image(systemName: "sparkles").frame(height: 15); keyHint("\u{2318}B") }
                .foregroundStyle(state.beautify ? QMPalette.app : Color.primary)
                .padding(.horizontal, 6).padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5).fill(state.beautify ? QMPalette.app.opacity(0.18) : Color.primary.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(state.beautify ? QMPalette.app : .clear, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Beautify").accessibilityValue(state.beautify ? "on" : "off").accessibilityIdentifier("beautify")
        .hoverTip(state.beautify ? "Beautify: on" : "Beautify: off", key: "\u{2318}B", "Background, rounded corners and a soft shadow round the finished picture.", id: "beautify")
    }

    /// Copy: looks like its neighbours; it turns green with a tick for two seconds right after copying (his ask, 8 Dec 2026).
    private var copyButton: some View {
        Button { state.onDone() } label: {
            HStack(spacing: 3) { Image(systemName: state.justCopied ? "checkmark" : "doc.on.doc").frame(height: 15); keyHint("\u{2318}C", onColour: state.justCopied) }
                .foregroundStyle(state.justCopied ? Color.white : Color.primary)
                .padding(.horizontal, 7).padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5).fill(state.justCopied ? QMPalette.done : Color.primary.opacity(0.08)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).keyboardShortcut("c", modifiers: .command)
        .accessibilityLabel(state.justCopied ? "Copied" : "Copy").accessibilityIdentifier("done")
        .hoverTip(state.justCopied ? "Copied" : "Copy", key: "\u{2318}C or Return", "Puts the picture on the clipboard; the window stays open.", id: "done")
    }

    /// 0.31 (his ask, 11 Dec 2026): a small see-through tab on the bar's top right edge with the app's name,
    /// so he remembers that Quick Mark lives inside AMS Hand Over.
    private var nameTab: some View {
        Text(AppNameTab.text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(QMPalette.app)
            .padding(.horizontal, 9).padding(.top, 2).padding(.bottom, 3)
            .background(UnevenRoundedRectangle(topLeadingRadius: 6, topTrailingRadius: 6).fill(.ultraThinMaterial))
            .background(UnevenRoundedRectangle(topLeadingRadius: 6, topTrailingRadius: 6).fill(QMPalette.app.opacity(0.10)))
            .overlay(UnevenRoundedRectangle(topLeadingRadius: 6, topTrailingRadius: 6).stroke(Color.primary.opacity(0.15), lineWidth: 1))
            .opacity(AppNameTab.opacity)
            .padding(.trailing, 14)
            .accessibilityIdentifier("app-name-tab")
            .hoverTip("AMS Hand Over app + Quick Mark", "Quick Mark is part of AMS Hand Over: its symbol in the menu bar opens both.", id: "app-name-tab")
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: -1) {
            nameTab
            bar
        }
        .fixedSize()
    }

    private var bar: some View {
        HStack(alignment: .center, spacing: 2) {
            Grip { state.onResetBarPlace() }
                .frame(width: 12, height: 44)
                .accessibilityLabel("Move the bar").accessibilityIdentifier("bar-grip")
                .hoverTip("Move the bar", "Drag to put the bar where you want it; it stays there. Double-click: back under the picture.", id: "grip")
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 0) {
                    ForEach(shownTools) { toolButton($0) }
                    options
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .background(RoundedRectangle(cornerRadius: 8).fill(state.barTool.paletteColour.opacity(0.04)))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(state.barTool.paletteColour.opacity(0.22), lineWidth: 1))
                        .padding(.leading, 6)
                        .accessibilityIdentifier("tool-settings")
                }
                Divider()
                HStack(spacing: 5) {
                    if bSend { action("iphone.and.arrow.forward", "Send to iPhone", key: "\u{2318}I", "Into the Hand Over list on the iPhone.", id: "send") { state.onSend() } }
                    if bPhotos { action("photo.on.rectangle", "To iPhone Photos", key: "\u{21E7}\u{2318}I", "The iPhone saves it straight into Photos.", id: "send-photos") { state.onSendPhotos() } }
                    if bQuick { action("message", "Send to \(QuickSend.name)", key: "\u{21E7}\u{2318}M", "Opens Messages with the picture; you press Send there.", id: "quick-send") { state.onQuickSend() } }
                    if bDrag {
                        DragOutChip(payload: state.dragPayload).frame(width: 30, height: 22)
                            .accessibilityLabel("Drag picture").accessibilityIdentifier("drag-out")
                            .hoverTip("Drag picture", "Drag from here into Mail, Notes, Slack \u{2026}", id: "drag-out")
                    }
                    if bBeautify { beautifyButton }
                    if bStyle { styleMenu }
                    if bPin { action("pin", "Pin", key: "\u{2318}P", "Keeps the finished picture floating above all windows.", id: "pin") { state.onPin() } }
                    if bSettings { action("gearshape", "Settings", key: "\u{2318},", "Opens Settings on the Quick Mark page; your marks stay.", id: "settings") { state.onSettings() } }
                    Spacer(minLength: 8)
                    HStack(spacing: 3) {
                        Image(systemName: "minus.magnifyingglass").foregroundStyle(QMPalette.news)
                        Slider(value: Binding(get: { Double(state.zoomShown) }, set: { state.onSetZoom(CGFloat($0)) }), in: 1...8)
                            .controlSize(.mini).frame(width: 56).accessibilityIdentifier("zoom-slider")
                        Text("\(Int((state.zoomShown * 100).rounded()))%").font(.caption).monospacedDigit().frame(width: 36, alignment: .leading)
                        if state.zoomShown > 1.001 {
                            Button("Fit") { state.onSetZoom(1) }.buttonStyle(.plain).foregroundStyle(QMPalette.news).accessibilityIdentifier("zoom-fit")
                        }
                    }
                    .hoverTip("Zoom the view", key: "\u{2318}+  \u{2318}\u{2212}  \u{2318}0", "Only the view: the copied picture is always the whole picture. Fit shows it whole again.", id: "zoom")
                    Button { state.onUndo() } label: {
                        HStack(spacing: 2) { Image(systemName: "arrow.uturn.backward"); keyHint("\u{2318}Z") }.foregroundStyle(state.canUndo ? QMPalette.undo : Color.secondary).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).disabled(!state.canUndo).accessibilityLabel("Undo").accessibilityIdentifier("undo")
                    .hoverTip("Undo", key: "\u{2318}Z", "Takes back the last change.", id: "undo")
                    Button { state.onRedo() } label: {
                        HStack(spacing: 2) { Image(systemName: "arrow.uturn.forward"); keyHint("\u{21E7}\u{2318}Z") }.foregroundStyle(state.canRedo ? QMPalette.undo : Color.secondary).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).disabled(!state.canRedo).accessibilityLabel("Redo").accessibilityIdentifier("redo")
                    .hoverTip("Redo", key: "\u{21E7}\u{2318}Z", "Puts back what Undo took away.", id: "redo")
                    Spacer(minLength: 8)
                    action("square.and.arrow.down", "Save", key: "\u{2318}S", "Keeps a PNG in \(AppSettings.folderName). Choose the folder in Settings, Quick Mark page.", id: "save") { state.onSave() }
                    copyButton
                    action("xmark", "Close", key: "\u{2318}W", "Closes the picture. Esc does the same, step by step.", id: "cancel") { state.onCancel() }
                }
            }
        }
        .font(.callout)
        .padding(.vertical, 6).padding(.leading, 3).padding(.trailing, 6)
        .frame(width: barWidth)
        .background(RoundedRectangle(cornerRadius: 9).fill(.regularMaterial))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.primary.opacity(0.15), lineWidth: 1))
        .fixedSize()
    }
}

/// A plain Mac menu that pops up under the pointer: each row has a picture, its name, its key and a tick on the chosen one.
enum BarMenu {
    struct Entry { let title: String; let key: String; let image: NSImage; let on: Bool; let run: () -> Void }
    private final class Target: NSObject {
        let run: () -> Void
        init(_ run: @escaping () -> Void) { self.run = run }
        @objc func go() { run() }
    }
    static func pop(_ entries: [Entry]) {
        let menu = NSMenu()
        menu.autoenablesItems = false
        for e in entries {
            let t = Target(e.run)
            let item = NSMenuItem(title: e.title, action: #selector(Target.go), keyEquivalent: e.key)
            item.keyEquivalentModifierMask = []
            item.target = t
            item.representedObject = t   // keeps the target alive while the menu is open
            item.image = e.image
            item.state = e.on ? .on : .off
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }
}

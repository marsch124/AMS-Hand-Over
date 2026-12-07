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
    override var intrinsicContentSize: NSSize { NSSize(width: 92, height: 22) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }

    override func draw(_ dirtyRect: NSRect) {
        QMPalette.appNS.withAlphaComponent(0.18).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 5, yRadius: 5).fill()
        QMPalette.appNS.setStroke()
        let b = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 5, yRadius: 5); b.lineWidth = 1; b.stroke()
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize), .foregroundColor: NSColor.labelColor]
        let t = "Drag picture"
        let size = (t as NSString).size(withAttributes: attrs)
        if let img = NSImage(systemSymbolName: "hand.draw", accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: 11, weight: .regular)) {
            let tinted = img.copy() as! NSImage
            tinted.lockFocus(); QMPalette.appNS.set(); NSRect(origin: .zero, size: tinted.size).fill(using: .sourceAtop); tinted.unlockFocus()
            let total = tinted.size.width + 4 + size.width
            let x = (bounds.width - total) / 2
            tinted.draw(at: NSPoint(x: x, y: (bounds.height - tinted.size.height) / 2), from: .zero, operation: .sourceOver, fraction: 1)
            (t as NSString).draw(at: NSPoint(x: x + tinted.size.width + 4, y: (bounds.height - size.height) / 2), withAttributes: attrs)
        }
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

struct ToolbarView: View {
    @ObservedObject var state: EditorState

    private func swatch(_ c: MarkColour) -> some View {
        let chosen = state.chosenColour(for: state.barTool)
        return Button { state.setColour(c) } label: {
            Circle().fill(c.swiftUI).frame(width: 14, height: 14)
                .overlay(Circle().stroke(Color.primary, lineWidth: chosen == c.ns ? 2 : 0).padding(-3))
                .padding(4)
        }
        .buttonStyle(.plain)
        .help(c.name)
        .accessibilityIdentifier("colour-\(c.rawValue)")
    }

    /// The key of a bottom-row button, small and grey after its name, like the tool letters in the top row.
    private func keyHint(_ key: String, onColour: Bool = false) -> some View {
        Text(key).font(.caption2).fixedSize()
            .foregroundStyle(onColour ? AnyShapeStyle(Color.white.opacity(0.75)) : AnyShapeStyle(.secondary))
    }

    private func toolButton(_ t: Tool) -> some View {
        Button { state.select(t) } label: {
            HStack(spacing: 3) {
                Image(systemName: t.symbol)
                Text(t.title).lineLimit(1).fixedSize()
                Text(t.key).font(.caption2).foregroundStyle(.secondary).fixedSize()
            }
            .foregroundStyle(t.paletteColour)
            .padding(.horizontal, 6).padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 5).fill(state.tool == t ? t.paletteColour.opacity(0.18) : .clear))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(state.tool == t ? t.paletteColour : .clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .help("\(t.title) (\(t.key))")
        .accessibilityIdentifier("tool-\(t.rawValue)")
    }

    @ViewBuilder private var options: some View {
        let t = state.barTool
        HStack(spacing: 8) {
            if t.hasColour {
                HStack(spacing: 0) { ForEach(MarkColour.allCases) { swatch($0) } }
            }
            if t.hasThickness || t == .counter {
                Picker("", selection: Binding(get: { state.shownThickness }, set: { state.setThickness($0) })) {
                    ForEach(Thickness.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 150)
                .accessibilityIdentifier("thickness")
            }
            switch t {
            case .rectangle:
                Toggle("See-through fill", isOn: state.filledB).accessibilityIdentifier("opt-fill")
                Toggle("Rounded corners", isOn: state.roundedB).accessibilityIdentifier("opt-rounded")
            case .line:
                Toggle("Dashed", isOn: state.dashedB).accessibilityIdentifier("opt-dashed")
                Text("Shift: 45°").foregroundStyle(.secondary)
                Picker("Ends", selection: state.capB) {
                    Text("Plain").tag(LineCap.none); Text("Dot").tag(LineCap.dot); Text("Bar").tag(LineCap.bar)
                }
                .pickerStyle(.segmented).frame(width: 150).accessibilityIdentifier("opt-caps")
            case .text:
                Toggle("Background box", isOn: state.boxB).accessibilityIdentifier("opt-box")
                Toggle("Bold", isOn: state.boldB).accessibilityIdentifier("opt-bold")
                Toggle("Size follows picture", isOn: $state.textFollows).accessibilityIdentifier("opt-follow")
                Picker("", selection: $state.textSize) { ForEach(TextSize.allCases, id: \.self) { Text($0.letter).tag($0) } }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 90).accessibilityIdentifier("opt-textsize")
            case .counter:
                Picker("", selection: Binding(get: { state.counter.style }, set: { state.counter.style = $0 })) {
                    Text("1 2 3").tag(CounterStyle.numbers); Text("A B C").tag(CounterStyle.letters)
                }
                .pickerStyle(.segmented).labelsHidden().frame(width: 100).accessibilityIdentifier("opt-counterstyle")
                Stepper("Next: \(CounterSequence.label(state.counter.next, style: state.counter.style))",
                        value: Binding(get: { state.counter.next }, set: { state.counter.setStart($0) }), in: 1...999)
                    .accessibilityIdentifier("opt-counternext")
            case .crop:
                Text("Drag on the picture; drag the edges to adjust.").foregroundStyle(.secondary)
                if state.crop != nil { Button("Reset crop") { state.checkpoint(); state.crop = nil }.accessibilityIdentifier("crop-reset") }
            case .arrow:
                if state.tool == .select, state.selection != nil {
                    Button("Straighten") { state.straightenSelected() }.accessibilityIdentifier("arrow-straighten")
                    Text("Drag the orange handle to bend it.").foregroundStyle(.secondary)
                } else {
                    Text("Hold Shift for a straight arrow at 45° steps.").foregroundStyle(.secondary)
                }
            case .select:
                Text("Click a mark to select it. Drag to move; Option-drag copies; \u{2318}D duplicates; Delete removes.").foregroundStyle(.secondary)
            case .pan:
                Text("Drag to move the picture. Space + drag works with every tool.").foregroundStyle(.secondary)
            case .zoom:
                Text("Click to zoom in, Option-click to zoom out, drag a frame to zoom to it.").foregroundStyle(.secondary)
            default: EmptyView()
            }
            Spacer(minLength: 0)
        }
        .font(.caption)
        .toggleStyle(.checkbox)
        .controlSize(.small)
        .frame(height: 22)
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
        } label: { Label(state.styleName ?? "Style", systemImage: "paintpalette") }
        .menuStyle(.borderlessButton).fixedSize().foregroundStyle(QMPalette.pen)
        .help("Saved colours and choices for a kind of job").accessibilityIdentifier("style-menu")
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

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 2) {
                ForEach(Tool.allCases) { toolButton($0) }
                Spacer(minLength: 4)
                HStack(spacing: 3) {
                    Image(systemName: "minus.magnifyingglass").foregroundStyle(QMPalette.news)
                    Slider(value: Binding(get: { Double(state.zoomShown) }, set: { state.onSetZoom(CGFloat($0)) }), in: 1...8)
                        .controlSize(.mini).frame(width: 56).accessibilityIdentifier("zoom-slider")
                    Text("\(Int((state.zoomShown * 100).rounded()))%").font(.caption).monospacedDigit().frame(width: 40, alignment: .leading)
                    if state.zoomShown > 1.001 {
                        Button("Fit") { state.onSetZoom(1) }.buttonStyle(.plain).foregroundStyle(QMPalette.news).help("Show the whole picture (\u{2318}0)").accessibilityIdentifier("zoom-fit")
                    }
                }
                .help("Zoom the view; the copied picture is always the whole picture")
                Button { state.onUndo() } label: {
                    Label { HStack(spacing: 3) { Text("Undo").fixedSize(); keyHint("\u{2318}Z") } } icon: { Image(systemName: "arrow.uturn.backward") }.foregroundStyle(state.canUndo ? QMPalette.undo : Color.secondary)
                }
                .buttonStyle(.plain).disabled(!state.canUndo).help("Undo (⌘Z)").accessibilityIdentifier("undo")
                Button { state.onRedo() } label: {
                    Label { HStack(spacing: 3) { Text("Redo").fixedSize(); keyHint("\u{21E7}\u{2318}Z") } } icon: { Image(systemName: "arrow.uturn.forward") }.foregroundStyle(state.canRedo ? QMPalette.undo : Color.secondary)
                }
                .buttonStyle(.plain).disabled(!state.canRedo).help("Redo (⇧⌘Z)").accessibilityIdentifier("redo")
            }
            Divider()
            options
            Divider()
            HStack(spacing: 6) {
                Button { state.onDone() } label: {
                    Label { HStack(spacing: 3) { Text(state.finished ? "Copied" : "Copy"); keyHint("\u{2318}C", onColour: true) } }
                        icon: { Image(systemName: state.finished ? "checkmark" : "doc.on.doc") }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 5).fill(QMPalette.done))   // always full colour, also in a window that is not in front
                }
                .buttonStyle(.plain).keyboardShortcut("c", modifiers: .command).help("Copy the picture (⌘C or Return)").accessibilityIdentifier("done")
                Button { state.onSend() } label: { Label { HStack(spacing: 3) { Text("Send to iPhone"); keyHint("\u{2318}I") } } icon: { Image(systemName: "iphone.and.arrow.forward") } }
                    .buttonStyle(.bordered).controlSize(.small).keyboardShortcut("i", modifiers: .command).help("Into the Hand Over list on the iPhone (⌘I)").accessibilityIdentifier("send")
                Button { state.onSendPhotos() } label: { Label { HStack(spacing: 3) { Text("To iPhone Photos"); keyHint("\u{21E7}\u{2318}I") } } icon: { Image(systemName: "photo.on.rectangle") } }
                    .buttonStyle(.bordered).controlSize(.small).keyboardShortcut("i", modifiers: [.command, .shift]).help("The iPhone saves it straight into Photos (⇧⌘I)").accessibilityIdentifier("send-photos")
                Button { state.onQuickSend() } label: { Label { HStack(spacing: 3) { Text("Send to \(QuickSend.name)"); keyHint("\u{21E7}\u{2318}M") } } icon: { Image(systemName: "message") } }
                    .buttonStyle(.bordered).controlSize(.small).keyboardShortcut("m", modifiers: [.command, .shift]).help("Opens Messages with the picture; you press Send there (⇧⌘M)").accessibilityIdentifier("quick-send")
                Button { state.onSave() } label: { Label { HStack(spacing: 3) { Text("Save"); keyHint("\u{2318}S") } } icon: { Image(systemName: "square.and.arrow.down") } }
                    .buttonStyle(.bordered).controlSize(.small).keyboardShortcut("s", modifiers: .command).help("Save a PNG in Pictures, Quick Mark (⌘S)").accessibilityIdentifier("save")
                DragOutChip(payload: state.dragPayload).frame(width: 92, height: 22).help("Drag the picture into Mail, Notes, Slack …")
                    .accessibilityIdentifier("drag-out")
                Toggle(isOn: $state.beautify) { HStack(spacing: 3) { Text("Beautify"); keyHint("\u{2318}B") } }.toggleStyle(.checkbox).controlSize(.small)
                    .keyboardShortcut("b", modifiers: .command).help("Background, rounded corners and a soft shadow round the finished picture (⌘B)").accessibilityIdentifier("beautify")
                styleMenu
                Spacer(minLength: 4)
                Button { state.onCancel() } label: { Label { HStack(spacing: 3) { Text("Close"); keyHint("\u{2318}W") } } icon: { Image(systemName: "xmark") } }
                    .buttonStyle(.bordered).controlSize(.small).keyboardShortcut("w", modifiers: .command).help("Close (⌘W or Esc)").accessibilityIdentifier("cancel")
            }
        }
        .font(.callout)
        .padding(6)
        .frame(width: 1050)
        .background(RoundedRectangle(cornerRadius: 9).fill(.regularMaterial))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.primary.opacity(0.15), lineWidth: 1))
        .fixedSize()
    }
}

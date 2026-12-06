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
            case .select:
                Text("Click a mark to select it. Drag to move. Delete removes.").foregroundStyle(.secondary)
            default: EmptyView()
            }
            Spacer(minLength: 0)
        }
        .font(.caption)
        .toggleStyle(.checkbox)
        .controlSize(.small)
        .frame(height: 22)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 2) {
                ForEach(Tool.allCases) { toolButton($0) }
                Spacer(minLength: 4)
                Button { state.onUndo() } label: {
                    Label("Undo", systemImage: "arrow.uturn.backward").foregroundStyle(state.canUndo ? QMPalette.undo : Color.secondary)
                }
                .buttonStyle(.plain).disabled(!state.canUndo).help("Undo (⌘Z)").accessibilityIdentifier("undo")
                Button { state.onRedo() } label: {
                    Label("Redo", systemImage: "arrow.uturn.forward").foregroundStyle(state.canRedo ? QMPalette.undo : Color.secondary)
                }
                .buttonStyle(.plain).disabled(!state.canRedo).help("Redo (⇧⌘Z)").accessibilityIdentifier("redo")
            }
            Divider()
            options
            Divider()
            HStack(spacing: 6) {
                Button { state.onDone() } label: {
                    Label(state.finished ? "Copied" : "Copy", systemImage: state.finished ? "checkmark" : "doc.on.doc")
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 5).fill(QMPalette.done))   // always full colour, also in a window that is not in front
                }
                .buttonStyle(.plain).help("Copy the picture (Return)").accessibilityIdentifier("done")
                Button { state.onSend() } label: { Label("Send to iPhone", systemImage: "iphone.and.arrow.forward") }
                    .buttonStyle(.bordered).controlSize(.small).accessibilityIdentifier("send")
                Button { state.onSave() } label: { Label("Save", systemImage: "square.and.arrow.down") }
                    .buttonStyle(.bordered).controlSize(.small).help("Save a PNG in Pictures, Quick Mark").accessibilityIdentifier("save")
                DragOutChip(payload: state.dragPayload).frame(width: 92, height: 22).help("Drag the picture into Mail, Notes, Slack …")
                    .accessibilityIdentifier("drag-out")
                Spacer(minLength: 4)
                Button { state.onCancel() } label: { Label("Close", systemImage: "xmark") }
                    .buttonStyle(.bordered).controlSize(.small).help("Close (Esc)").accessibilityIdentifier("cancel")
            }
        }
        .font(.callout)
        .padding(6)
        .frame(width: 790)
        .background(RoundedRectangle(cornerRadius: 9).fill(.regularMaterial))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.primary.opacity(0.15), lineWidth: 1))
        .fixedSize()
    }
}

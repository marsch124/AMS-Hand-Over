import SwiftUI
import UIKit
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

    private var colour: Int { colours[tool] ?? 0 }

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
            Button { finish() } label: { Label("Send to Mac", systemImage: "paperplane.fill") }
                .buttonStyle(.borderedProminent).tint(Palette.send)
                .disabled(image == nil)
                .accessibilityIdentifier("mark.done")
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
    }

    // MARK: Picture

    private var canvasArea: some View {
        GeometryReader { g in
            if let image {
                let fit = fitted(image.size, in: g.size)
                ZStack {
                    MarkedPicture(image: image, items: state.items + (draft.map { [$0] } ?? []), start: start, letters: letters)
                    cropOverlay
                }
                .frame(width: fit.width, height: fit.height)
                .contentShape(Rectangle())
                .gesture(drag(in: fit))
                .position(x: g.size.width / 2, y: g.size.height / 2)
                .accessibilityIdentifier("mark.canvas")
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(6)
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

    // MARK: Gestures

    private func norm(_ p: CGPoint, _ size: CGSize) -> CGPoint {
        CGPoint(x: min(1, max(0, p.x / size.width)), y: min(1, max(0, p.y / size.height)))
    }

    private func drag(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                let p = norm(v.location, size)
                if dragStart == nil { dragStart = norm(v.startLocation, size) }
                let s = dragStart ?? p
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
            .onEnded { v in
                let p = norm(v.location, size)
                let s = dragStart ?? p
                dragStart = nil
                let moved = hypot((p.x - s.x) * size.width, (p.y - s.y) * size.height)
                switch tool {
                case .arrow, .rectangle, .line:
                    if moved > 6, var it = draft { it.a = s; it.b = p; add(it) }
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
                draft = nil; draftCrop = nil
            }
    }

    // MARK: Changes and undo

    private func push() { history.append(state) }
    private func add(_ it: MarkItem) { push(); state.items.append(it) }
    private func undo() { if let last = history.popLast() { state = last } }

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
            Text(tool.hint).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                if tool == .crop {
                    Button { if state.crop != nil { push(); state.crop = nil } } label: { Label("Reset crop", systemImage: "arrow.counterclockwise") }
                        .buttonStyle(.bordered).tint(MarkPalette.colours[tool.defaultColour])
                        .disabled(state.crop == nil).accessibilityIdentifier("mark.resetcrop")
                    Spacer()
                } else {
                    ForEach(MarkPalette.colours.indices, id: \.self) { i in
                        Button { colours[tool] = i } label: {
                            Circle().fill(MarkPalette.colours[i]).frame(width: 24, height: 24)
                                .overlay(Circle().strokeBorder(Color.primary, lineWidth: i == colour ? 3 : 0).padding(-3))
                        }
                        .buttonStyle(.plain).padding(2)
                        .accessibilityLabel(MarkPalette.names[i]).accessibilityIdentifier("mark.colour.\(i)")
                    }
                    Spacer(minLength: 4)
                    ForEach(0..<3, id: \.self) { t in
                        Button { thickness = t } label: {
                            Capsule().fill(MarkPalette.colours[colour]).frame(width: 22, height: CGFloat(3 + t * 3))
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
                            .foregroundStyle(MarkPalette.colours[colour])
                            .padding(.horizontal, 10).padding(.vertical, 3)
                            .background(Capsule().fill(MarkPalette.colours[colour].opacity(0.25)))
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
                        .foregroundStyle(t == tool ? Color.white : MarkPalette.colours[colours[t] ?? t.defaultColour])
                        .background(RoundedRectangle(cornerRadius: 9).fill(t == tool ? MarkPalette.colours[colours[t] ?? t.defaultColour] : Color.clear))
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
        if let d = try? Data(contentsOf: source.url), let u = UIImage(data: d) { image = u.normalised() } else { failed = true }
    }

    @MainActor private func finish() {
        guard let image else { return }
        if state.isEmpty { done(.original); return }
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

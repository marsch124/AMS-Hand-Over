import SwiftUI
import QuickMarkCore

/// 0.46: one place to set what each tool starts with — colour, size and its own choices.
/// It writes the same saved values the marking bar remembers, so a new picture opens with them.
struct QMToolDefaultsPage: View {
    @State private var colours: [Tool: MarkColour] = Dictionary(uniqueKeysWithValues: Tool.allCases.map { ($0, AppSettings.colour(for: $0)) })
    @State private var sizes: [Tool: Thickness] = Dictionary(uniqueKeysWithValues: Tool.allCases.map { ($0, ToolSize.load($0.rawValue, from: .standard)) })
    @State private var text = TextChoices.load(from: .standard)
    @AppStorage("rectFilled") private var rectFilled = false
    @AppStorage("rectRounded") private var rectRounded = true
    @AppStorage("rectFillPercent") private var fillPercent = 25.0
    @AppStorage("line.dashed") private var lineDashed = false
    @AppStorage("line.cap") private var lineCap = LineCap.none.rawValue
    @AppStorage("pen.marker") private var penMarker = false
    @AppStorage("marker.colour") private var markerColour = MarkColour.yellow.rawValue

    private func colourRow(_ t: Tool) -> some View {
        Picker(selection: Binding(get: { colours[t] ?? t.defaultColour }, set: { colours[t] = $0; AppSettings.setColour($0, for: t) })) {
            ForEach(MarkColour.allCases) { c in Label(c.name, systemImage: "circle.fill").foregroundStyle(c.swiftUI).tag(c) }
        } label: { Label(t.title, systemImage: "circle.fill").foregroundStyle(t.paletteColour) }
        .accessibilityIdentifier("tooldef-colour-\(t.rawValue)")
    }
    private func sizeRow(_ t: Tool, _ names: [String]) -> some View {
        Picker(selection: Binding(get: { sizes[t] ?? .medium }, set: { sizes[t] = $0; ToolSize.save($0, for: t.rawValue, to: .standard) })) {
            ForEach(Array(Thickness.allCases.enumerated()), id: \.offset) { i, th in Text(names[i]).tag(th) }
        } label: { Text("\(t.title) size") }
        .pickerStyle(.segmented).accessibilityIdentifier("tooldef-size-\(t.rawValue)")
    }
    private func resetAll() {
        let d = UserDefaults.standard
        for t in Tool.allCases { d.removeObject(forKey: "colour.\(t.rawValue)"); d.removeObject(forKey: ToolSize.key(t.rawValue)) }
        for k in [TextChoices.keyName, "rectFilled", "rectRounded", "rectFillPercent", "line.dashed", "line.cap", "pen.marker", "marker.colour"] { d.removeObject(forKey: k) }
        colours = Dictionary(uniqueKeysWithValues: Tool.allCases.map { ($0, AppSettings.colour(for: $0)) })
        sizes = Dictionary(uniqueKeysWithValues: Tool.allCases.map { ($0, ToolSize.load($0.rawValue, from: d)) })
        text = TextChoices.load(from: d)
        rectFilled = false; rectRounded = true; fillPercent = 25; lineDashed = false; lineCap = LineCap.none.rawValue; penMarker = false; markerColour = MarkColour.yellow.rawValue
    }
    private func saveText() { text.save(to: .standard) }

    var body: some View {
        Form {
            Section {
                ForEach(Tool.allCases.filter(\.hasColour)) { colourRow($0) }
                Text("The colour each tool starts with. Changing it in the marking bar changes it here too.").font(.caption).foregroundStyle(.secondary)
            } header: { Text("Colours").foregroundStyle(QMPalette.arrow) }
            Section {
                sizeRow(.arrow, ["Thin", "Medium", "Thick"])
                sizeRow(.rectangle, ["Thin", "Medium", "Thick"])
                sizeRow(.line, ["Thin", "Medium", "Thick"])
                sizeRow(.pen, ["Thin", "Medium", "Thick"])
                sizeRow(.counter, ["Small", "Medium", "Large"])
            } header: { Text("Line thickness and number circles").foregroundStyle(QMPalette.box) }
            Section {
                Picker("Size", selection: Binding(get: { text.size }, set: { text.size = $0; saveText() })) {
                    ForEach(TextSize.allCases, id: \.rawValue) { Text($0.letter).tag($0.rawValue) }
                }.pickerStyle(.segmented).accessibilityIdentifier("tooldef-text-size")
                Toggle("Bold", isOn: Binding(get: { text.bold }, set: { text.bold = $0; saveText() }))
                Toggle("Coloured box behind the words", isOn: Binding(get: { text.box }, set: { text.box = $0; saveText() }))
                Toggle("Outline", isOn: Binding(get: { text.outline }, set: { text.outline = $0; saveText() }))
                Toggle("Size follows the picture", isOn: Binding(get: { text.follows }, set: { text.follows = $0; saveText() }))
            } header: { Text("Text").foregroundStyle(QMPalette.text) }
            Section {
                Toggle("Filled (see-through)", isOn: $rectFilled)
                Toggle("Rounded corners", isOn: $rectRounded)
                HStack { Text("Fill strength"); Slider(value: $fillPercent, in: 0...100, step: 5); Text("\(Int(fillPercent)) %").monospacedDigit().frame(width: 48, alignment: .trailing) }
            } header: { Text("Rectangle").foregroundStyle(QMPalette.box) }
            Section {
                Toggle("Dashed", isOn: $lineDashed)
                Picker("Ends", selection: $lineCap) {
                    Text("Plain").tag(LineCap.none.rawValue); Text("Dot").tag(LineCap.dot.rawValue); Text("Bar").tag(LineCap.bar.rawValue)
                }.pickerStyle(.segmented)
            } header: { Text("Line").foregroundStyle(QMPalette.line) }
            Section {
                Toggle("Pen draws a see-through Marker (its colour is the Marker colour below; the Pen colour above is for the plain pen)", isOn: $penMarker)
                Picker("Marker colour", selection: $markerColour) {
                    ForEach(MarkColour.allCases) { Text($0.name).tag($0.rawValue) }
                }
            } header: { Text("Pen").foregroundStyle(QMPalette.pen) }
            Section {
                Button("Put every tool back to its first colour and size") { resetAll() }
                    .buttonStyle(MainButtonStyle()).accessibilityIdentifier("tooldef-reset")
                Text("These are what a NEW picture starts with. A picture already open keeps its choices.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            colours = Dictionary(uniqueKeysWithValues: Tool.allCases.map { ($0, AppSettings.colour(for: $0)) })
            sizes = Dictionary(uniqueKeysWithValues: Tool.allCases.map { ($0, ToolSize.load($0.rawValue, from: .standard)) })
            text = TextChoices.load(from: .standard)
        }
    }
}

import SwiftUI
import UIKit
import MessageUI
import HandOverCore

// iPhone: history (reopen with marks still editable), style sets, beautify and quick send — the same as on the Mac.

// MARK: Marks as data

struct MarkItemRecord: Codable {
    var tool: String
    var colour: Int, thickness: Int
    var a: [Double], b: [Double]
    var points: [Double]
    var text: String
    var bend: Double
    var filled: Bool, rounded: Bool, dashed: Bool
    var cap: Int
    var box: Bool, bold: Bool
    var textSize: Int
    /// 0.51: a text's free size; older saved marks have none.
    var textScale: Double?

    init(_ m: MarkItem) {
        tool = m.tool.rawValue; colour = m.colour; thickness = m.thickness
        a = [m.a.x, m.a.y].map(Double.init); b = [m.b.x, m.b.y].map(Double.init)
        points = m.points.flatMap { [Double($0.x), Double($0.y)] }
        text = m.text; bend = Double(m.bend)
        filled = m.filled; rounded = m.rounded; dashed = m.dashed; cap = m.cap
        box = m.box; bold = m.bold; textSize = m.textSize
        textScale = m.textScale.map { Double($0) }
    }

    var item: MarkItem? {
        guard let t = MarkTool(rawValue: tool) else { return nil }
        var m = MarkItem(tool: t, colour: colour, thickness: thickness)
        if a.count == 2 { m.a = CGPoint(x: a[0], y: a[1]) }
        if b.count == 2 { m.b = CGPoint(x: b[0], y: b[1]) }
        var p: [CGPoint] = []
        var i = 0
        while i + 1 < points.count { p.append(CGPoint(x: points[i], y: points[i + 1])); i += 2 }
        m.points = p
        m.text = text; m.bend = CGFloat(bend)
        m.filled = filled; m.rounded = rounded; m.dashed = dashed; m.cap = cap
        m.box = box; m.bold = bold; m.textSize = textSize
        if let t = textScale, t > 0 { m.textScale = min(TextScaleRule.largest, max(TextScaleRule.smallest, CGFloat(t))) }
        return m
    }
}

// MARK: History

/// The last 20 marked pictures on this iPhone: the picture without marks, the marks as data and a small finished copy.
enum MarkHistory {
    struct Saved: Codable {
        var items: [MarkItemRecord]
        var crop: [Double]?
        var start: Int
        var letters: Bool
        var name: String
        var date: Date
        /// 0.52: the note under the picture; pictures marked before have none.
        var note: String? = nil
    }
    struct Entry: Identifiable { let folder: URL; let saved: Saved; var id: String { folder.lastPathComponent }
        var thumb: URL { folder.appendingPathComponent("thumb.jpg") } }

    static let keep = 20
    static var root: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Mark History", isDirectory: true)
    }

    static func list() -> [Entry] {
        let dirs = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return dirs.compactMap { d -> Entry? in
            guard let data = try? Data(contentsOf: d.appendingPathComponent("marks.json")),
                  let s = try? JSONDecoder().decode(Saved.self, from: data) else { return nil }
            return Entry(folder: d, saved: s)
        }.sorted { $0.saved.date > $1.saved.date }
    }

    /// `session` keeps one entry per marking session; marking a reopened picture again replaces its entry.
    static func store(session: String, original: URL, name: String, state: MarkState, start: Int, letters: Bool, finished: UIImage, hiddenBase: UIImage? = nil) {
        let d = root.appendingPathComponent(session, isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        let base = d.appendingPathComponent("original")
        if let hiddenBase, let png = hiddenBase.pngData() {
            // The picture has a Hide mark: only the version with the hidden areas already blocked out is kept.
            try? png.write(to: base, options: .atomic)
        } else if !FileManager.default.fileExists(atPath: base.path) { try? FileManager.default.copyItem(at: original, to: base) }
        let k = min(1, 240 / max(finished.size.width, finished.size.height))
        let small = UIGraphicsImageRenderer(size: CGSize(width: finished.size.width * k, height: finished.size.height * k)).image { _ in
            finished.draw(in: CGRect(x: 0, y: 0, width: finished.size.width * k, height: finished.size.height * k))
        }
        try? small.jpegData(compressionQuality: 0.8)?.write(to: d.appendingPathComponent("thumb.jpg"))
        let s = Saved(items: state.items.map(MarkItemRecord.init),
                      crop: state.crop.map { [$0.minX, $0.minY, $0.width, $0.height].map(Double.init) },
                      start: start, letters: letters, name: name, date: Date(), note: state.note.isEmpty ? nil : state.note)
        if let data = try? JSONEncoder().encode(s) { try? data.write(to: d.appendingPathComponent("marks.json")) }
        for old in list().dropFirst(keep) { try? FileManager.default.removeItem(at: old.folder) }
    }

    /// A copy of the original picture in its own temporary folder (the Mark screen tidies its folder away), plus the marks.
    static func reopen(_ e: Entry) -> (url: URL, state: MarkState)? {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("reopen-\(UUID().uuidString)", isDirectory: true)
        let ext = (e.saved.name as NSString).pathExtension.isEmpty ? "png" : (e.saved.name as NSString).pathExtension
        let url = dir.appendingPathComponent(((e.saved.name as NSString).deletingPathExtension) + "." + ext)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: e.folder.appendingPathComponent("original"), to: url)
        } catch { return nil }
        var st = MarkState()
        st.items = e.saved.items.compactMap(\.item)
        if let c = e.saved.crop, c.count == 4 { st.crop = CGRect(x: c[0], y: c[1], width: c[2], height: c[3]) }
        st.note = NoteBandRule.clean(e.saved.note ?? "")
        return (url, st)
    }
}

// MARK: Style sets

struct MarkStyleSet: Codable, Identifiable {
    var id: String { name }
    var name: String
    var colours: [String: Int]
    var thickness: Int
    var filled: Bool, rounded: Bool, dashed: Bool
    var cap: Int
    var box: Bool, bold: Bool
    var textSize: Int
    /// 0.51: each tool's own thickness (tool name: 0, 1, 2); older sets have only the one `thickness`.
    var sizes: [String: Int]? = nil

    static let key = "markStyleSets"
    static func all() -> [MarkStyleSet] {
        guard let d = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([MarkStyleSet].self, from: d)) ?? []
    }
    static func put(_ s: MarkStyleSet) {
        var sets = all().filter { $0.name != s.name }
        sets.append(s); sets.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        UserDefaults.standard.set(try? JSONEncoder().encode(sets), forKey: key)
    }
    static func remove(_ name: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(all().filter { $0.name != name }), forKey: key)
    }
}

// MARK: What each tool remembers

/// 0.51: every tool keeps its own colour and its own thickness between pictures (the Share sheet keeps its own copy).
enum MarkPrefs {
    static func colours() -> [MarkTool: Int] {
        Dictionary(uniqueKeysWithValues: MarkTool.allCases.map {
            ($0, MarkMemory.value(MarkMemory.colourKey($0.rawValue), fallback: $0.defaultColour, range: 0...(MarkPalette.colours.count - 1), in: .standard))
        })
    }
    static func sizes() -> [MarkTool: Int] {
        Dictionary(uniqueKeysWithValues: MarkTool.allCases.map {
            ($0, MarkMemory.value(MarkMemory.sizeKey($0.rawValue), fallback: 1, range: 0...2, in: .standard))
        })
    }
    static func keep(colour: Int, for t: MarkTool) { UserDefaults.standard.set(colour, forKey: MarkMemory.colourKey(t.rawValue)) }
    static func keep(size: Int, for t: MarkTool) { UserDefaults.standard.set(size, forKey: MarkMemory.sizeKey(t.rawValue)) }
}

// MARK: Beautify

enum MarkBeauty: String, CaseIterable, Identifiable {
    case grey, white, blue, violet, sand
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var colour: UIColor {
        switch self {
        case .grey: UIColor(red: 0.90, green: 0.91, blue: 0.93, alpha: 1)
        case .white: .white
        case .blue: UIColor(red: 0.80, green: 0.87, blue: 0.98, alpha: 1)
        case .violet: UIColor(red: 0.88, green: 0.84, blue: 0.98, alpha: 1)
        case .sand: UIColor(red: 0.97, green: 0.92, blue: 0.84, alpha: 1)
        }
    }
    static let key = "beautyBackground"
    static let onKey = "beautify"
    static var chosen: MarkBeauty { MarkBeauty(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .grey }

    /// The picture on a calm background, with rounded corners and a soft shadow (same sizes as the Mac).
    static func apply(_ img: UIImage) -> UIImage {
        let w = img.size.width * img.scale, h = img.size.height * img.scale
        let pad = min(160, max(40, max(w, h) * 0.06)).rounded()
        let radius = max(8, min(w, h) * 0.02)
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1; fmt.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: w + pad * 2, height: h + pad * 2), format: fmt).image { c in
            chosen.colour.setFill(); c.fill(CGRect(x: 0, y: 0, width: w + pad * 2, height: h + pad * 2))
            let r = CGRect(x: pad, y: pad, width: w, height: h)
            let path = UIBezierPath(roundedRect: r, cornerRadius: radius)
            c.cgContext.saveGState()
            c.cgContext.setShadow(offset: CGSize(width: 0, height: pad * 0.12), blur: pad * 0.45, color: UIColor.black.withAlphaComponent(0.28).cgColor)
            UIColor.white.setFill(); path.fill()
            c.cgContext.restoreGState()
            path.addClip()
            img.draw(in: r)
        }
    }
}

// MARK: Note under the picture

/// 0.52: the note printed in a band under the finished picture: warm paper, dark words, a thin line between.
/// The picture itself is untouched. A picture narrower than 480 pixels sits in the middle of a 480 wide page.
enum NoteBand {
    static let paper = UIColor(red: 0.97, green: 0.96, blue: 0.93, alpha: 1)
    static let ink = UIColor(white: 0.10, alpha: 1)

    static func apply(_ img: UIImage, note: String) -> UIImage {
        let text = NoteBandRule.clean(note)
        guard !text.isEmpty else { return img }
        let w = img.size.width * img.scale, h = img.size.height * img.scale
        let page = NoteBandRule.canvasWidth(pictureWidth: w)
        var fs = NoteBandRule.fontSize(width: page), pad = NoteBandRule.pad(fontSize: fs)
        var attrs: [NSAttributedString.Key: Any] = [:]
        var textH: CGFloat = 0
        // A very long note gets smaller words, so the band stays at most three quarters as tall as the page is wide
        // (a short note is never touched; below 20 the words stay 20 and the band may be taller).
        while true {
            let para = NSMutableParagraphStyle()
            para.lineBreakMode = .byWordWrapping; para.lineSpacing = (fs * 0.18).rounded()
            attrs = [.font: UIFont.systemFont(ofSize: fs, weight: .medium), .foregroundColor: ink, .paragraphStyle: para]
            let room = CGSize(width: page - pad * 2, height: .greatestFiniteMagnitude)
            textH = ceil((text as NSString).boundingRect(with: room, options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil).height)
            if textH + pad * 2 <= page * 0.75 || fs <= 20 { break }
            fs = max(20, (fs * 0.85).rounded(.down)); pad = NoteBandRule.pad(fontSize: fs)
        }
        let bandH = textH + pad * 2
        // Not opaque, so a picture with see-through parts keeps them; ordinary colours only, which halves the memory
        // on wide-colour screens (the Share sheet has little).
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1; fmt.opaque = false; fmt.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: page, height: h + bandH), format: fmt).image { c in
            let x = ((page - w) / 2).rounded()
            paper.setFill()
            if x > 0 {      // a narrow picture: paper on both sides of it
                c.fill(CGRect(x: 0, y: 0, width: x, height: h)); c.fill(CGRect(x: x + w, y: 0, width: page - x - w, height: h))
            }
            img.draw(in: CGRect(x: x, y: 0, width: w, height: h))
            c.fill(CGRect(x: 0, y: h, width: page, height: bandH))
            UIColor(white: 0, alpha: 0.22).setFill(); c.fill(CGRect(x: 0, y: h, width: page, height: max(1, (fs * 0.06).rounded())))
            (text as NSString).draw(with: CGRect(x: pad, y: h + pad, width: page - pad * 2, height: textH),
                                    options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil)
        }
    }
}

// MARK: Quick send

enum QuickSend {
    static let nameKey = "quickSendName"
    static let addressKey = "quickSendAddress"
    static var name: String { UserDefaults.standard.string(forKey: nameKey).flatMap { $0.isEmpty ? nil : $0 } ?? "Anna" }
    static var address: String { UserDefaults.standard.string(forKey: addressKey) ?? "" }
}

/// Messages with the picture and the one quick-send person filled in; he presses Send there.
struct MessageComposer: UIViewControllerRepresentable {
    let png: Data
    let finish: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(finish: finish) }
    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let vc = MFMessageComposeViewController()
        vc.recipients = [QuickSend.address]
        vc.addAttachmentData(png, typeIdentifier: "public.png", filename: "Marked.png")
        vc.messageComposeDelegate = context.coordinator
        return vc
    }
    func updateUIViewController(_ vc: MFMessageComposeViewController, context: Context) {}

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let finish: () -> Void
        init(finish: @escaping () -> Void) { self.finish = finish }
        func messageComposeViewController(_ c: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) { finish() }
    }
}

// MARK: Recent marks screen

/// The last 20 marked pictures; a tap opens one with its marks still editable.
struct RecentMarksView: View {
    let open: (MarkHistory.Entry) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var entries = MarkHistory.list()

    var body: some View {
        NavigationStack {
            Group {
                if entries.isEmpty {
                    ContentUnavailableView("No marked pictures yet", systemImage: "clock", description: Text("Pictures you mark appear here, with their marks still editable."))
                } else {
                    ScrollView {
                        Text("Tap one to open it with its marks still editable.").font(.footnote).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.top, 6)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                            ForEach(entries) { e in
                                Button { dismiss(); open(e) } label: {
                                    VStack(spacing: 2) {
                                        (UIImage(contentsOfFile: e.thumb.path).map { Image(uiImage: $0).resizable() } ?? Image(systemName: "photo").resizable())
                                            .scaledToFit().frame(height: 90).frame(maxWidth: .infinity)
                                            .background(Color.secondary.opacity(0.1)).clipShape(RoundedRectangle(cornerRadius: 6))
                                        Text(e.saved.date.formatted(date: .abbreviated, time: .shortened)).font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("recent.\(e.id)")
                            }
                        }
                        .padding(12)
                    }
                }
            }
            .navigationTitle("Recent marks").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

/// Settings page for marking: beautify background and the quick-send person. Cancel leaves everything as it was.
struct MarkSettingsPage: View {
    @Environment(\.dismiss) private var dismiss
    @State private var beauty = MarkBeauty.chosen.rawValue
    @State private var qsName = QuickSend.name
    @State private var qsAddress = QuickSend.address

    var body: some View {
        Form {
            Section {
                Picker("Background", selection: $beauty) { ForEach(MarkBeauty.allCases) { Text($0.title).tag($0.rawValue) } }
                    .accessibilityIdentifier("settings.beauty")
            } header: { Text("Beautify").foregroundStyle(Palette.folder) } footer: {
                Text("With Beautify on (Mark screen, More), the picture sits on this colour with rounded corners and a soft shadow.")
            }
            Section {
                LabeledContent("Name") {
                    TextField("Name on the button", text: $qsName).textFieldStyle(.seen).multilineTextAlignment(.leading).accessibilityIdentifier("settings.qs.name")
                }
                LabeledContent("Send to") {
                    TextField("Phone number or email", text: $qsAddress).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                        .autocorrectionDisabled().textFieldStyle(.seen).multilineTextAlignment(.leading).accessibilityIdentifier("settings.qs.address")
                }
            } header: { Text("Quick send").foregroundStyle(Palette.news) } footer: {
                Text("\u{201C}Send to \(qsName.isEmpty ? "Anna" : qsName)\u{201D} on the Mark screen (More) opens Messages with the picture and this person filled in; you press Send there.")
            }
        }
        .navigationTitle("Marking").navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("settings.mark.cancel") }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    UserDefaults.standard.set(beauty, forKey: MarkBeauty.key)
                    UserDefaults.standard.set(qsName, forKey: QuickSend.nameKey)
                    UserDefaults.standard.set(qsAddress.trimmingCharacters(in: .whitespaces), forKey: QuickSend.addressKey)
                    dismiss()
                }
                .fontWeight(.semibold).accessibilityIdentifier("settings.mark.save")
            }
        }
    }
}

import AppKit
import SwiftUI
import QuickMarkCore

// History (reopen with marks still editable), style sets, beautify and quick send.

// MARK: Marks as data

/// A mark written as plain data, so a picture can be reopened later with its marks still editable.
struct MarkRecord: Codable {
    var kind: String
    var points: [Double]          // x, y pairs, or a rect as x, y, w, h
    var text: String?
    var flags: [String: Bool]?
    var number: Double?           // bend, text size, counter radius
    var cap: String?
    var rgba: [Double]
    var width: Double
    var angle: Double

    init(_ m: Mark) {
        let c = m.colour.usingColorSpace(.sRGB) ?? m.colour
        rgba = [Double(c.redComponent), Double(c.greenComponent), Double(c.blueComponent), Double(c.alphaComponent)]
        width = Double(m.width); angle = Double(m.angle)
        func pts(_ p: [CGPoint]) -> [Double] { p.flatMap { [Double($0.x), Double($0.y)] } }
        switch m.kind {
        case .arrow(let a, let b, let k): kind = "arrow"; points = pts([a, b]); number = Double(k)
        case .rect(let r, let f, let ro): kind = "rect"; points = [r.minX, r.minY, r.width, r.height].map(Double.init); flags = ["filled": f, "rounded": ro]
        case .line(let a, let b, let d, let cp): kind = "line"; points = pts([a, b]); flags = ["dashed": d]; cap = cp.rawValue
        case .pen(let p): kind = "pen"; points = pts(p)
        case .text(let o, let s, let size, let bold, let box): kind = "text"; points = pts([o]); text = s; number = Double(size); flags = ["bold": bold, "box": box]
        case .counter(let c, let label, let r): kind = "counter"; points = pts([c]); text = label; number = Double(r)
        }
    }

    var mark: Mark? {
        var p: [CGPoint] = []
        var i = 0
        while i + 1 < points.count { p.append(CGPoint(x: points[i], y: points[i + 1])); i += 2 }
        let k: Mark.Kind
        switch kind {
        case "arrow" where p.count == 2: k = .arrow(p[0], p[1], bend: CGFloat(number ?? 0))
        case "rect" where points.count == 4:
            k = .rect(CGRect(x: points[0], y: points[1], width: points[2], height: points[3]), filled: flags?["filled"] ?? false, rounded: flags?["rounded"] ?? false)
        case "line" where p.count == 2: k = .line(p[0], p[1], dashed: flags?["dashed"] ?? false, cap: LineCap(rawValue: cap ?? "") ?? .none)
        case "pen" where !p.isEmpty: k = .pen(p)
        case "text" where p.count == 1: k = .text(origin: p[0], text ?? "", size: CGFloat(number ?? 18), bold: flags?["bold"] ?? true, box: flags?["box"] ?? false)
        case "counter" where p.count == 1: k = .counter(centre: p[0], label: text ?? "1", radius: CGFloat(number ?? 13))
        default: return nil
        }
        let colour = NSColor(srgbRed: rgba[safe: 0] ?? 1, green: rgba[safe: 1] ?? 0, blue: rgba[safe: 2] ?? 0, alpha: rgba[safe: 3] ?? 1)
        return Mark(kind: k, colour: colour, width: CGFloat(width), angle: CGFloat(angle))
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

// MARK: History

/// The last 20 marked pictures: the picture without marks, the marks as data, and a small finished copy for the menu.
enum History {
    struct Saved: Codable {
        var width: Double, height: Double
        var crop: [Double]?
        var marks: [MarkRecord]
        var date: Date
    }
    struct Item { let folder: URL; let date: Date; var thumb: URL { folder.appendingPathComponent("finished.png") } }

    static let keep = 20
    static var root: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AMS Hand Over/History", isDirectory: true)
    }

    static func list() -> [Item] {
        let dirs = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return dirs.compactMap { d -> Item? in
            guard let data = try? Data(contentsOf: d.appendingPathComponent("marks.json")),
                  let s = try? JSONDecoder().decode(Saved.self, from: data) else { return nil }
            return Item(folder: d, date: s.date)
        }.sorted { $0.date > $1.date }
    }

    /// One folder per editing session; saving again replaces it. Only the newest 20 stay.
    static func store(session: UUID, base: CGImage, pointSize: CGSize, marks: [Mark], crop: CGRect?, finished: Data?) {
        let d = root.appendingPathComponent(session.uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        let basePath = d.appendingPathComponent("base.png")
        if !FileManager.default.fileExists(atPath: basePath.path), let png = MarkDrawing.pngData(base) { try? png.write(to: basePath) }
        if let finished { try? finished.write(to: d.appendingPathComponent("finished.png")) }
        let s = Saved(width: Double(pointSize.width), height: Double(pointSize.height),
                      crop: crop.map { [$0.minX, $0.minY, $0.width, $0.height].map(Double.init) },
                      marks: marks.map(MarkRecord.init), date: Date())
        if let data = try? JSONEncoder().encode(s) { try? data.write(to: d.appendingPathComponent("marks.json")) }
        for old in list().dropFirst(keep) { try? FileManager.default.removeItem(at: old.folder) }
    }

    static func load(_ item: Item) -> (image: CGImage, size: CGSize, marks: [Mark], crop: CGRect?)? {
        guard let data = try? Data(contentsOf: item.folder.appendingPathComponent("marks.json")),
              let s = try? JSONDecoder().decode(Saved.self, from: data),
              let src = CGImageSourceCreateWithURL(item.folder.appendingPathComponent("base.png") as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        let crop = s.crop.flatMap { $0.count == 4 ? CGRect(x: $0[0], y: $0[1], width: $0[2], height: $0[3]) : nil }
        return (img, CGSize(width: s.width, height: s.height), s.marks.compactMap(\.mark), crop)
    }
}

// MARK: Style sets

/// Saved colours and choices for a kind of job, e.g. "Bug report".
struct StyleSet: Codable, Identifiable {
    var id: String { name }
    var name: String
    var colours: [String: String]
    var thickness: String
    var rectFilled: Bool, rectRounded: Bool, lineDashed: Bool
    var lineCap: String
    var textBox: Bool, textBold: Bool
    var textSize: String

    static let key = "styleSets"
    static func all() -> [StyleSet] {
        guard let d = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([StyleSet].self, from: d)) ?? []
    }
    static func saveAll(_ sets: [StyleSet]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(sets), forKey: key)
    }
    static func put(_ s: StyleSet) {
        var sets = all().filter { $0.name != s.name }
        sets.append(s); sets.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        saveAll(sets)
    }
    static func remove(_ name: String) { saveAll(all().filter { $0.name != name }) }
}

extension EditorState {
    func currentStyle(named name: String) -> StyleSet {
        StyleSet(name: name, colours: Dictionary(uniqueKeysWithValues: colours.map { ($0.key.rawValue, $0.value.rawValue) }),
                 thickness: thickness.rawValue, rectFilled: rectFilled, rectRounded: rectRounded, lineDashed: lineDashed,
                 lineCap: lineCap.rawValue, textBox: textBox, textBold: textBold, textSize: textSize.rawValue)
    }
    func apply(_ s: StyleSet) {
        for (t, c) in s.colours {
            if let tool = Tool(rawValue: t), let colour = MarkColour(rawValue: c) { colours[tool] = colour; AppSettings.setColour(colour, for: tool) }
        }
        thickness = Thickness(rawValue: s.thickness) ?? thickness
        rectFilled = s.rectFilled; rectRounded = s.rectRounded; lineDashed = s.lineDashed
        lineCap = LineCap(rawValue: s.lineCap) ?? lineCap
        textBox = s.textBox; textBold = s.textBold
        textSize = TextSize(rawValue: s.textSize) ?? textSize
        styleName = s.name
    }
}

// MARK: Beautify

enum BeautyBackground: String, CaseIterable, Identifiable {
    case grey, white, blue, violet, sand
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var ns: NSColor {
        switch self {
        case .grey: return NSColor(srgbRed: 0.90, green: 0.91, blue: 0.93, alpha: 1)
        case .white: return .white
        case .blue: return NSColor(srgbRed: 0.80, green: 0.87, blue: 0.98, alpha: 1)
        case .violet: return NSColor(srgbRed: 0.88, green: 0.84, blue: 0.98, alpha: 1)
        case .sand: return NSColor(srgbRed: 0.97, green: 0.92, blue: 0.84, alpha: 1)
        }
    }
    static let key = "beautyBackground"
    static var chosen: BeautyBackground { BeautyBackground(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .grey }
}

extension MarkDrawing {
    /// The picture on a calm background, with rounded corners and a soft shadow.
    static func beautify(_ img: CGImage, background: NSColor) -> CGImage? {
        let w = CGFloat(img.width), h = CGFloat(img.height)
        let pad = min(160, max(40, max(w, h) * 0.06)).rounded()
        let radius = max(8, min(w, h) * 0.02)
        let W = Int(w + pad * 2), H = Int(h + pad * 2)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        ctx.setFillColor(background.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
        let r = CGRect(x: pad, y: pad, width: w, height: h)
        let path = CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -pad * 0.12), blur: pad * 0.45, color: NSColor.black.withAlphaComponent(0.28).cgColor)
        ctx.addPath(path); ctx.setFillColor(NSColor.white.cgColor); ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(path); ctx.clip()
        ctx.draw(img, in: r)
        ctx.restoreGState()
        return ctx.makeImage()
    }
}

// MARK: Quick send

/// One person the marked picture goes to in Messages (Messages opens with the picture; you press Send there).
enum QuickSend {
    static let nameKey = "quickSendName"
    static let addressKey = "quickSendAddress"
    static var name: String { UserDefaults.standard.string(forKey: nameKey).flatMap { $0.isEmpty ? nil : $0 } ?? "Anna" }
    static var address: String { UserDefaults.standard.string(forKey: addressKey) ?? "" }

    static func send(_ url: URL) -> Bool {
        guard !address.isEmpty, let service = NSSharingService(named: .composeMessage) else { return false }
        service.recipients = [address]
        guard service.canPerform(withItems: [url]) else { return false }
        service.perform(withItems: [url])
        return true
    }
}

// MARK: Straight help

enum Snap {
    /// `b` turned round `a` to the nearest 45 degrees, same length.
    static func to45(from a: CGPoint, to b: CGPoint) -> CGPoint {
        let dx = b.x - a.x, dy = b.y - a.y
        let len = hypot(dx, dy)
        guard len > 0 else { return b }
        let step = CGFloat.pi / 4
        let ang = (atan2(dy, dx) / step).rounded() * step
        return CGPoint(x: a.x + cos(ang) * len, y: a.y + sin(ang) * len)
    }
}

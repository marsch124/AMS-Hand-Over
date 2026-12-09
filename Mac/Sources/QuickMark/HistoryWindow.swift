import SwiftUI
import AppKit
import Vision
import QuickMarkCore

// 0.25: the History window — the pictures in Pictures › Hand Over history as a grid (4 in a row, newest first),
// found by the text in them. Opened by ⌃⌥H, by the menu line "History…" and by amshandover://history.

/// The text in each history picture (Apple's Vision, on this Mac), remembered in shot-text.json so a picture is read once.
final class ShotTextStore {
    static let shared = ShotTextStore()
    private struct Entry: Codable { var date: Double; var text: String }
    private var known: [String: Entry]
    private var busy: Set<String> = []
    private let queue = DispatchQueue(label: "com.schabbauer.AMSHandOver.shot-text", qos: .utility)
    /// Called on the main thread when a picture's text arrived.
    var onChange: (() -> Void)?

    private static var file: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AMS Hand Over", isDirectory: true)
        return dir.appendingPathComponent("shot-text.json")
    }

    private init() {
        known = (try? Data(contentsOf: Self.file)).flatMap { try? JSONDecoder().decode([String: Entry].self, from: $0) } ?? [:]
    }

    /// nil = not read yet (or the picture changed since).
    func text(name: String, date: Date) -> String? {
        guard let e = known[name], e.date == date.timeIntervalSince1970 else { return nil }
        return e.text
    }

    /// Reads what is new or changed, one picture after the other; forgets pictures that left the folder.
    func read(_ shots: [HistoryModel.Shot]) {
        let names = Set(shots.map(\.name))
        let before = known.count
        if !shots.isEmpty { known = known.filter { names.contains($0.key) } }   // an empty look forgets nothing
        if known.count != before { save() }
        for s in shots where text(name: s.name, date: s.date) == nil && !busy.contains(s.name) {
            busy.insert(s.name)
            queue.async {
                let text = Self.recognise(s.url)
                DispatchQueue.main.async {
                    self.busy.remove(s.name)
                    // A picture that cannot be opened counts as one without text, so "Reading…" always ends;
                    // when the file changes (still being written) its date changes and it is read again.
                    self.known[s.name] = Entry(date: s.date.timeIntervalSince1970, text: text ?? "")
                    if self.busy.isEmpty { self.save() }
                    self.onChange?()
                }
            }
        }
    }

    private func save() {
        guard let d = try? JSONEncoder().encode(known) else { return }
        do {
            try FileManager.default.createDirectory(at: Self.file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try d.write(to: Self.file, options: .atomic)
        } catch { NSLog("Hand Over: could not keep the pictures' text: \(error)") }
    }

    /// English, Swedish and German, as far as this Mac knows them. "" = a picture without text; nil = could not open it.
    private static func recognise(_ url: URL) -> String? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let can = (try? request.supportedRecognitionLanguages()) ?? []
        let wanted = ["en-US", "sv-SE", "de-DE"].filter(can.contains)
        if !wanted.isEmpty { request.recognitionLanguages = wanted }
        do { try VNImageRequestHandler(cgImage: cg).perform([request]) }
        catch { NSLog("Hand Over: could not read the text in \(url.lastPathComponent): \(error)"); return "" }
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }
}

final class HistoryModel: ObservableObject {
    struct Shot: Identifiable {
        let name: String, url: URL, date: Date
        var id: String { name }
    }
    @Published var shots: [Shot] = []
    @Published var query = ""
    @Published var selectedName: String?
    @Published var big = false
    /// The choice is kept by the picture's name, so a search that fills in does not move the outline off it.
    var selected: Int {
        get { shown.firstIndex { $0.name == selectedName } ?? 0 }
        set { let l = shown; selectedName = l.indices.contains(newValue) ? l[newValue].name : nil }
    }

    private var thumbs: [String: NSImage] = [:]

    var words: [String] { HistoryRules.words(query) }

    /// The pictures the search keeps (all of them with no words).
    var shown: [Shot] {
        let w = words
        guard !w.isEmpty else { return shots }
        return shots.filter { s in
            guard let t = ShotTextStore.shared.text(name: s.name, date: s.date) else { return false }
            return HistoryRules.fits(text: t, words: w)
        }
    }

    /// How many pictures still wait for their text (only counted while searching).
    var unread: Int { shots.filter { ShotTextStore.shared.text(name: $0.name, date: $0.date) == nil }.count }

    var chosen: Shot? { let l = shown; return l.indices.contains(selected) ? l[selected] : nil }

    func excerpt(_ s: Shot) -> String? {
        guard !words.isEmpty, let t = ShotTextStore.shared.text(name: s.name, date: s.date) else { return nil }
        return HistoryRules.excerpt(text: t, words: words)
    }

    func reload() {
        let keys: [URLResourceKey] = [.creationDateKey, .contentModificationDateKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: ShotFolder.folder, includingPropertiesForKeys: keys)) ?? []
        let all = urls.compactMap { u -> Shot? in
            let n = u.lastPathComponent
            guard !n.hasPrefix("."), ["png", "jpg", "jpeg"].contains(u.pathExtension.lowercased()) else { return nil }
            let v = try? u.resourceValues(forKeys: Set(keys))
            return Shot(name: n, url: u, date: [v?.creationDate, v?.contentModificationDate].compactMap { $0 }.max() ?? .distantPast)
        }
        shots = Array(all.sorted { $0.date > $1.date }.prefix(ShotHistory.keep))
        ShotTextStore.shared.read(shots)
    }

    private var loading: Set<String> = []
    private let thumbQueue = DispatchQueue(label: "com.schabbauer.AMSHandOver.history-thumbs", qos: .userInitiated)

    /// The small picture of a cell: from the cache, or made in the background (the grid redraws when it is ready).
    func thumb(_ s: Shot) -> NSImage? {
        let key = "\(s.name)|\(s.date.timeIntervalSince1970)"
        if let t = thumbs[key] { return t }
        if loading.insert(key).inserted {
            let url = s.url
            thumbQueue.async { [weak self] in
                let img = Self.make(url, max: 360)
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.loading.remove(key)
                    if let img { self.thumbs[key] = img }
                    self.objectWillChange.send()
                }
            }
        }
        return nil
    }

    private var bigCache: (key: String, image: NSImage)?
    /// The chosen picture, big (made once while it stays chosen).
    func bigImage(_ s: Shot) -> NSImage? {
        let key = "\(s.name)|\(s.date.timeIntervalSince1970)"
        if let c = bigCache, c.key == key { return c.image }
        guard let img = Self.make(s.url, max: 2200) else { return nil }
        bigCache = (key, img)
        return img
    }

    private static func make(_ url: URL, max: Int) -> NSImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                    kCGImageSourceCreateThumbnailWithTransform: true,
                                                                    kCGImageSourceThumbnailMaxPixelSize: max] as CFDictionary) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }
}

struct HistoryView: View {
    @ObservedObject var model: HistoryModel
    var pick: (HistoryModel.Shot) -> Void
    @FocusState private var searchFocused: Bool
    @Environment(\.colorScheme) private var scheme
    private let accent = QMPalette.app

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Label("History", systemImage: "clock.arrow.circlepath").font(.title3.bold()).foregroundStyle(accent)
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField(HistoryRules.searchPlaceholder, text: $model.query)
                        .textFieldStyle(.plain).multilineTextAlignment(.leading)
                        .focused($searchFocused).focusEffectDisabled()
                        .accessibilityIdentifier("historySearch")
                }
                .padding(.horizontal, 8).padding(.vertical, 5)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.35), lineWidth: 1))
            }
            ZStack {
                grid
                if model.big, let s = model.chosen, let img = model.bigImage(s) {
                    Image(nsImage: img).resizable().interpolation(.high).scaledToFit()
                        .padding(8).frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.background)
                        .accessibilityIdentifier("historyBig")
                }
            }
            if !model.words.isEmpty, model.unread > 0 {
                Text(HistoryRules.reading(done: model.shots.count - model.unread, total: model.shots.count))
                    .font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("historyReading")
            }
            Text("↩ Copy the picture  ·  ⌘↩ Change its marks  ·  Space Look at it  ·  ← → ↑ ↓ Move  ·  Esc Close")
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                .accessibilityIdentifier("historyKeys")
        }
        .padding(12)
        // At night a lighter grey than the window's own black, so it does not melt into a dark app behind it.
        .background(scheme == .dark ? Color(white: 0.17) : Color.clear)
        .onAppear { searchFocused = true }
        .onChange(of: model.query) { _, _ in model.selectedName = nil; model.big = false }
    }

    @ViewBuilder private var grid: some View {
        let list = model.shown
        if list.isEmpty {
            VStack {
                Text(model.shots.isEmpty ? "No pictures yet. Capture something and it stays here."
                     : model.words.isEmpty ? "" : "No picture with “\(model.query.trimmingCharacters(in: .whitespaces))” in it.")
                    .font(.callout).foregroundStyle(.secondary).padding(.top, 8)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: HistoryRules.columns), spacing: 12) {
                        ForEach(Array(list.enumerated()), id: \.element.id) { i, s in
                            cell(s, chosen: i == model.selected)
                                .id(s.id)
                                .onTapGesture(count: 2) { model.selected = i; pick(s) }
                                .onTapGesture { model.selected = i }
                        }
                    }
                    .padding(4)
                }
                .onChange(of: model.selected) { _, i in
                    if list.indices.contains(i) { proxy.scrollTo(list[i].id) }
                }
            }
        }
    }

    private func cell(_ s: HistoryModel.Shot, chosen: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            ZStack {
                RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.12))
                if let t = model.thumb(s) {
                    Image(nsImage: t).resizable().interpolation(.high).scaledToFit().padding(2)
                }
            }
            .frame(height: 96)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(accent, lineWidth: chosen ? 3 : 0))
            Text(HistoryRules.when(s.date)).font(.caption).foregroundStyle(chosen ? Color.primary : Color.secondary)
            if let e = model.excerpt(s) {
                Text(e).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("historyPicture")
    }
}

enum HistoryWindowController {
    private static var window: NSWindow?
    private static var model: HistoryModel?
    private static var monitor: Any?
    private static var open: ((String) -> Void)?

    /// `openMarks`: ⌘↩ hands the picture's file name to the marking editor.
    static func show(openMarks: @escaping (String) -> Void) {
        open = openMarks
        if let w = window, let m = model {
            m.query = ""; m.big = false; m.selectedName = nil; m.reload()
            if w.isMiniaturized { w.deminiaturize(nil) }
            bringToFront(w)
            return
        }
        let m = HistoryModel()
        m.reload()
        ShotTextStore.shared.onChange = { m.objectWillChange.send() }
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 560), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        w.title = "History"
        w.isReleasedWhenClosed = false
        w.minSize = NSSize(width: 560, height: 380)
        w.contentView = NSHostingView(rootView: HistoryView(model: m, pick: { copy($0) }))
        w.center()
        window = w; model = m
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in handle(e) ? nil : e }
        var token: NSObjectProtocol?
        token = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { _ in
            if let token { NotificationCenter.default.removeObserver(token) }
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil; window = nil; model = nil
            ShotTextStore.shared.onChange = nil
        }
        w.level = .floating   // above the other apps' windows: the app has no Dock icon, so a normal window can stay behind
        bringToFront(w)
    }

    /// A menu-bar app is not "active" when a key is pressed in another app: the window must put itself in front.
    private static func bringToFront(_ w: NSWindow) {
        w.level = .floating
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
        w.orderFrontRegardless()
    }

    private static func handle(_ e: NSEvent) -> Bool {
        guard let w = window, let m = model, e.window === w else { return false }
        // A letter being composed (dead keys ´ ¨ on a Swedish keyboard): Return and the arrows belong to the field.
        if let editor = w.firstResponder as? NSTextView, editor.hasMarkedText() { return false }
        let mods = e.modifierFlags.intersection([.command, .option, .control, .shift])
        let count = m.shown.count
        switch Int(e.keyCode) {
        case 123 where mods.isEmpty: m.selected = HistoryRules.move(m.selected, by: -1, count: count); return true
        case 124 where mods.isEmpty: m.selected = HistoryRules.move(m.selected, by: 1, count: count); return true
        case 125 where mods.isEmpty: m.selected = HistoryRules.move(m.selected, by: HistoryRules.columns, count: count); return true
        case 126 where mods.isEmpty: m.selected = HistoryRules.move(m.selected, by: -HistoryRules.columns, count: count); return true
        case 36, 76:
            guard let s = m.chosen else { NSSound.beep(); return true }
            if mods == .command { w.close(); open?(s.name) } else { copy(s) }
            return true
        case 49 where mods.isEmpty && m.query.isEmpty:   // Space looks at the picture while the search is empty
            if m.chosen != nil { m.big.toggle() }
            return true
        case 53:   // Esc: back from the big picture, then clear the search, then close
            if m.big { m.big = false } else if !m.query.isEmpty { m.query = "" } else { w.close() }
            return true
        default: return false
        }
    }

    /// ↩: the picture goes on the clipboard (paste with ⌘V) and the window closes.
    private static func copy(_ s: HistoryModel.Shot) {
        guard let data = try? Data(contentsOf: s.url) else { NSSound.beep(); return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setData(data, forType: .png)
        window?.close()
    }
}

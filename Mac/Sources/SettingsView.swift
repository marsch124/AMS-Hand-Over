import SwiftUI
import AppKit
import HandOverCore
import QuickMarkCore

enum SettingsPage: String, CaseIterable, Identifiable {
    case start, general, mark, tools, keys, guide, news
    var id: String { rawValue }
    var title: String { switch self { case .start: "Start"; case .general: "General"; case .mark: "Quick Mark"; case .tools: "Tool defaults"; case .keys: "Keys"; case .guide: "How it works"; case .news: "What's new" } }
    var symbol: String { switch self { case .start: "play.circle"; case .general: "gearshape"; case .mark: "viewfinder"; case .tools: "slider.horizontal.3"; case .keys: "keyboard"; case .guide: "questionmark.circle"; case .news: "sparkles" } }
    var colour: Color { switch self { case .start: Palette.guide; case .general: Palette.folder; case .mark: QMPalette.app; case .tools: QMPalette.box; case .keys: QMPalette.arrow; case .guide: Palette.guide; case .news: Palette.news } }
}

struct FullColourStyle: ButtonStyle {
    let tint: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.body).foregroundStyle(Color.white)
            .padding(.horizontal, 12).padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(tint.opacity(configuration.isPressed ? 0.75 : 1)))
            .contentShape(RoundedRectangle(cornerRadius: 7))
    }
}

struct QuietStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.body).foregroundStyle(Color.primary)
            .padding(.horizontal, 12).padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(Color.secondary.opacity(configuration.isPressed ? 0.30 : 0.18)))
            .contentShape(RoundedRectangle(cornerRadius: 7))
    }
}

/// One of several to pick from: full colour when chosen, quiet when not. One style, so the button keeps its keyboard focus.
struct ChoiceStyle: ButtonStyle {
    let tint: Color, on: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.body).foregroundStyle(on ? Color.white : Color.primary)
            .padding(.horizontal, 12).padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 7).fill(on ? tint.opacity(configuration.isPressed ? 0.75 : 1) : Color.secondary.opacity(configuration.isPressed ? 0.30 : 0.18)))
            .contentShape(RoundedRectangle(cornerRadius: 7))
    }
}

struct SettingsView: View {
    static let height: CGFloat = 610
    @ObservedObject var model: MacModel
    let close: () -> Void
    @State var page: SettingsPage = .general
    @State private var draft: MacSettings
    /// Read each time Settings opens, before the menu is drawn: filled later, the menu showed Automatic for a chosen voice.
    @State private var voices: [String: [(id: String, name: String)]]

    init(model: MacModel, close: @escaping () -> Void, page: SettingsPage = .general) {
        self.model = model; self.close = close; _page = State(initialValue: page)
        _draft = State(initialValue: model.settings)
        _voices = State(initialValue: Self.readVoices())
    }

    var body: some View {
        HStack(spacing: 0) {
            List(SettingsPage.allCases, selection: Binding<SettingsPage?>(get: { page }, set: { if let p = $0 { page = p } })) { p in
                Label { Text(p.title) } icon: { Image(systemName: p.symbol).foregroundStyle(p.colour) }
                    .tag(p).accessibilityIdentifier("settings.tab.\(p.rawValue)")
            }
            .listStyle(.sidebar)
            .safeAreaInset(edge: .bottom) {
                Text(Guide.versionLine).font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.bottom, 10)
                    .accessibilityIdentifier("settings.version")
            }
            .frame(width: 160)
            Divider()
            VStack(spacing: 0) {
                Group {
                    switch page {
                    case .start: start
                    case .general: general
                    case .mark: QMGeneralPage()
                    case .tools: QMToolDefaultsPage()
                    case .keys: QMKeysPage()
                    case .guide: GuideSwitch()
                    case .news: WhatsNewView(releases: GuideData.releases + QMGuideData.releases.map { Release(version: "Quick Mark \($0.version)", date: $0.date, sections: $0.sections) })
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                Divider()
                footer
            }
        }
        .frame(minWidth: 620, idealWidth: 620, minHeight: Self.height, idealHeight: Self.height)
    }

    private var chosenFolder: URL {
        var stale = false
        if let b = draft.destinationBookmark,
           let u = try? URL(resolvingBookmarkData: b, options: [.withSecurityScope, .withoutUI, .withoutMounting], relativeTo: nil, bookmarkDataIsStale: &stale) { return u }
        return draft.destinationPath.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? MacModel.defaultDestination
    }

    /// 0.56: opens the folder in Finder. Hand Over's own folder is made if nothing has arrived yet; another one that is gone is said.
    private func openFolder() {
        let u = chosenFolder
        let scoped = u.startAccessingSecurityScopedResource()
        defer { if scoped { u.stopAccessingSecurityScopedResource() } }
        if draft.destinationPath == nil, draft.destinationBookmark == nil {
            try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        }
        if !FolderWords.inBin(u.path), FileManager.default.fileExists(atPath: u.path), NSWorkspace.shared.open(URL(fileURLWithPath: FolderWords.real(u.path), isDirectory: true)) { return }
        let a = NSAlert()
        a.messageText = "This folder cannot be opened"
        a.informativeText = FolderWords.real(u.path) + "\n\nIt may be in the Bin or moved, or its disk is not connected. Choose another folder or press Default."
        a.runModal()
    }

    private var start: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Hand Over lives in the menu bar at the top right of your screen, as a small tray symbol. It receives files from your iPhone, and it marks screenshots.").font(.body)
            VStack(alignment: .leading, spacing: 8) {
                startStep(symbol: "ipad.and.iphone", "On the iPhone or iPad, share a picture or file and choose Hand Over. It lands here in a folder for the day, under Downloads, Hand Over.")
                startStep(symbol: "desktopcomputer", "Press \(KeyWords.name(AppSettings.combo(.area))) to take a screenshot of an area, then mark it with arrows, boxes, text or numbers.")
                startStep(symbol: "desktopcomputer", "Press Copy to paste it anywhere, or Send to iPhone to carry it to the phone.")
            }
            Text("Can you not see the symbol? A crowded menu bar or a menu bar hider can cover it. Files still arrive, and the screenshot key still works. The first screenshot asks the Mac once for Screen Recording permission.")
                .font(.callout).foregroundStyle(.secondary)
            Spacer()
        }
        .padding(16)
    }

    /// One thing you can do, with the symbol of the device where you do it (not a number: the steps are not one process in order).
    private func startStep(symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).font(.title3).foregroundStyle(Palette.guide).frame(width: 30)
            Text(text)
        }
    }

    /// 0.55: which sound, once or twice; 0.57: or words of his own, said aloud. Every click plays it, also on the one already chosen.
    private var arrivalSounds: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                ForEach(ArrivalSound.allCases, id: \.self) { s in
                    soundButton(s.rawValue, on: !draft.arrivalSpeaks && draft.arrivalSound == s, id: "settings.sound.\(s.rawValue)") { draft.arrivalSound = s; draft.arrivalSpeaks = false }
                }
                soundButton("Spoken text", on: draft.arrivalSpeaks, id: "settings.sound.words") { draft.arrivalSpeaks = true }
            }
            if draft.arrivalSpeaks {
                textRow("Picture", "photo", .picture, $draft.arrivalWords)
                textRow("File", "doc", .file, $draft.arrivalWordsFile)
                textRow("Link, text", "link", .link, $draft.arrivalWordsLink)
                HStack(spacing: 6) {
                    rowLabel("Voice", "person.wave.2")
                    Picker("Voice", selection: voicePick) {
                        Text("Automatic").tag("")
                        ForEach(["English", "German", "Swedish"], id: \.self) { l in
                            Section(l) { ForEach(voices[l] ?? [], id: \.id) { v in Text(v.name).tag(v.id) } }
                        }
                    }
                    .labelsHidden().accessibilityIdentifier("settings.sound.voice")
                    Picker("Speed", selection: Binding(get: { draft.arrivalPace }, set: { draft.arrivalPace = $0; ArrivalPlayer.tryOut(draft) })) {
                        ForEach(ArrivalPace.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize().accessibilityIdentifier("settings.sound.pace")
                }
            }
            HStack(spacing: 6) {
                soundButton("Once", on: !draft.arrivalTwice, id: "settings.sound.once") { draft.arrivalTwice = false }
                soundButton("Twice", on: draft.arrivalTwice, id: "settings.sound.twice") { draft.arrivalTwice = true }
                Text(draft.arrivalSpeaks ? "Empty: it says the grey words." : "Click to hear it.").font(.callout).foregroundStyle(.secondary).padding(.leading, 4)
            }
        }
        .padding(.leading, 20)
        .disabled(!draft.soundOnArrival).opacity(draft.soundOnArrival ? 1 : 0.4)
    }

    private func rowLabel(_ title: String, _ symbol: String) -> some View {
        Label { Text(title) } icon: { Image(systemName: symbol).foregroundStyle(Palette.folder).frame(width: 20) }.frame(width: 84, alignment: .leading)
    }

    /// 0.58: one kind of arrival, its text and its own try-out.
    private func textRow(_ title: String, _ symbol: String, _ kind: ArrivalKind, _ text: Binding<String>) -> some View {
        HStack(spacing: 6) {
            rowLabel(title, symbol)
            TextField(kind.standard, text: text).textFieldStyle(.roundedBorder).font(.body)
                .accessibilityLabel("Text to say for: \(title)").accessibilityIdentifier("settings.sound.text.\(kind.rawValue)")
                .onChange(of: text.wrappedValue) { _, new in
                    if new.count > ArrivalWords.limit { text.wrappedValue = String(new.prefix(ArrivalWords.limit)) }
                }
            Button { ArrivalPlayer.tryOut(draft, kind) } label: { Label("Listen", systemImage: "speaker.wave.2.fill") }
                .buttonStyle(FullColourStyle(tint: Palette.folder)).accessibilityIdentifier("settings.sound.listen.\(kind.rawValue)")
        }
    }

    /// The voices by language, each name with its country where a language has several ("Daniel, UK").
    private static func readVoices() -> [String: [(id: String, name: String)]] {
        var all: [String: [(id: String, name: String)]] = [:]
        for (title, code) in [("English", "en"), ("German", "de"), ("Swedish", "sv")] {
            let found = ArrivalPlayer.voices(code)
            let several = Set(found.map { $0.language }).count > 1
            all[title] = found.map { v in
                let land = v.language.split(separator: "-").last.map { $0 == "GB" ? "UK" : String($0) }
                let mark = v.quality == .premium ? " (Premium)" : v.quality == .enhanced ? " (Enhanced)" : ""
                let name = v.name.contains("(") ? v.name : v.name + mark   // Apple may already write the quality in the name
                return (id: v.identifier, name: several && land != nil ? "\(name), \(land!)" : name)
            }
        }
        return all
    }

    /// A choice is heard at once. A voice that is no longer on this Mac shows as Automatic, as it is spoken.
    private var voicePick: Binding<String> {
        Binding(get: {
            guard let v = draft.arrivalVoice, voices.values.contains(where: { $0.contains { $0.id == v } }) else { return "" }
            return v
        }, set: { draft.arrivalVoice = $0.isEmpty ? nil : $0; ArrivalPlayer.tryOut(draft) })
    }

    private func soundButton(_ title: String, on: Bool, id: String, pick: @escaping () -> Void) -> some View {
        Button(title) { pick(); ArrivalPlayer.tryOut(draft) }
            .accessibilityIdentifier(id).accessibilityAddTraits(on ? .isSelected : [])
            .buttonStyle(ChoiceStyle(tint: Palette.folder, on: on))
    }

    private var general: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label { Text("Received files go to").font(.headline) } icon: { Image(systemName: "folder") }.foregroundStyle(Palette.folder)
            HStack(spacing: 8) {
                let path = chosenFolder.path
                Button { openFolder() } label: {
                    Text(FolderWords.short(path)).font(.body).underline().lineLimit(1).truncationMode(.middle)
                        .foregroundStyle(Palette.folder).contentShape(Rectangle())
                }
                .buttonStyle(.plain).help(FolderWords.real(path) + "\nClick to open it in Finder.")
                .accessibilityHint("Opens the folder in Finder").accessibilityIdentifier("settings.folder")
                .frame(maxWidth: .infinity, alignment: .leading)
                Button("Choose…") { choose() }.buttonStyle(FullColourStyle(tint: Palette.folder)).accessibilityIdentifier("settings.choose")
                Button("Default") { draft.destinationPath = nil; draft.destinationBookmark = nil }.buttonStyle(QuietStyle())
            }
            Divider()
            Toggle("Open at login", isOn: $draft.openAtLogin).accessibilityIdentifier("settings.login")
            Toggle("Sound when something arrives", isOn: $draft.soundOnArrival).accessibilityIdentifier("settings.sound")
            arrivalSounds
            Toggle("Put an arriving picture on the clipboard", isOn: $draft.pictureToClipboard).accessibilityIdentifier("settings.pictureClipboard")
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Label { Text("Pictures in the menu") } icon: { Image(systemName: "photo").foregroundStyle(Palette.folder) }.fixedSize()
                    Picker("", selection: $draft.largeMenuPictures) {
                        Text("Small").tag(false)
                        Text("Large").tag(true)
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(width: 150).accessibilityIdentifier("settings.menuPictures")
                }
                Text("The pictures under Last received and Recent pictures.").font(.callout).foregroundStyle(.secondary).padding(.leading, 28)
            }
            VStack(alignment: .leading, spacing: 2) {
                Toggle("Move day folders older than 30 days to the Bin", isOn: $draft.binOldFolders).accessibilityIdentifier("settings.binOld")
                Text("Only folders named like 2026-12-05 inside your Hand Over folder; they go to the Bin, nothing is deleted for good.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.leading, 20)
            }
            Divider()
            HStack(spacing: 6) {
                Image(systemName: model.problem == nil ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(model.problem == nil ? Palette.delivered : Palette.problem)
                Text(model.problem ?? "Watching the inbox.").font(.body)
            }
            Spacer()
        }
        .padding(12)
    }

    private var footer: some View {
        HStack {
            Spacer()
            if page == .general {
                Button("Cancel") { close() }.keyboardShortcut(.cancelAction).buttonStyle(QuietStyle()).accessibilityIdentifier("settings.cancel")
                Button("Save") { model.save(draft); close() }.keyboardShortcut(.defaultAction).buttonStyle(FullColourStyle(tint: Palette.send)).accessibilityIdentifier("settings.save")
            } else {
                Button("Done") { close() }.keyboardShortcut(.cancelAction).buttonStyle(FullColourStyle(tint: Palette.send))
            }
        }
        .padding(8)
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = false; panel.canCreateDirectories = true
        panel.prompt = "Choose"
        panel.message = "Choose the folder where received files go."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        draft.destinationPath = url.path
        draft.destinationBookmark = try? url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
    }
}

enum SettingsWindowController {
    private static var window: NSWindow?

    /// `inFront`: above the floating marking window. `onClose` runs after the window has gone.
    static func show(model: MacModel, page: SettingsPage = .general, inFront: Bool = false, onClose: (() -> Void)? = nil) {
        if let old = window { window = nil; old.close() }   // cleared first: the old window's close handler then does nothing
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: SettingsView.height), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "AMS Hand Over Mac"
        w.isReleasedWhenClosed = false
        if inFront { w.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1) }
        w.contentView = NSHostingView(rootView: SettingsView(model: model, close: { [weak w] in w?.close() }, page: page))
        w.center()
        window = w
        NSApp.setActivationPolicy(.regular)   // a Dock icon while the window is open
        var token: NSObjectProtocol?
        token = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { _ in
            if let token { NotificationCenter.default.removeObserver(token) }
            ArrivalPlayer.endTryOut()
            guard window === w else { return }   // replaced by a newer Settings window: that one keeps the Dock icon
            window = nil
            NSApp.setActivationPolicy(.accessory)
            if let onClose { DispatchQueue.main.async { onClose() } }
        }
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }
}

/// How it works: Hand Over's parts and Quick Mark's parts, one button each.
struct GuideSwitch: View {
    @State private var which = 0
    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $which) {
                Text("Hand Over").tag(0)
                Text("Quick Mark").tag(1)
            }
            .pickerStyle(.segmented).labelsHidden().padding(8)
            Divider()
            if which == 0 { HowItWorksView(parts: GuideData.parts, signs: GuideData.signs) } else { QMGuideView() }
        }
    }
}

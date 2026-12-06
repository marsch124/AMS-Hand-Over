import SwiftUI
import AppKit
import HandOverCore

enum SettingsPage: String, CaseIterable, Identifiable {
    case start, general, guide, news
    var id: String { rawValue }
    var title: String { switch self { case .start: "Start"; case .general: "General"; case .guide: "How it works"; case .news: "What's new" } }
    var symbol: String { switch self { case .start: "play.circle"; case .general: "gearshape"; case .guide: "questionmark.circle"; case .news: "sparkles" } }
    var colour: Color { switch self { case .start: Palette.guide; case .general: Palette.folder; case .guide: Palette.guide; case .news: Palette.news } }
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

struct SettingsView: View {
    @ObservedObject var model: MacModel
    let close: () -> Void
    @State var page: SettingsPage = .general
    @State private var draft: MacSettings

    init(model: MacModel, close: @escaping () -> Void, page: SettingsPage = .general) {
        self.model = model; self.close = close; _page = State(initialValue: page)
        _draft = State(initialValue: model.settings)
    }

    var body: some View {
        HStack(spacing: 0) {
            List(SettingsPage.allCases, selection: Binding<SettingsPage?>(get: { page }, set: { if let p = $0 { page = p } })) { p in
                Label { Text(p.title) } icon: { Image(systemName: p.symbol).foregroundStyle(p.colour) }
                    .tag(p).accessibilityIdentifier("settings.tab.\(p.rawValue)")
            }
            .listStyle(.sidebar).frame(width: 160)
            Divider()
            VStack(spacing: 0) {
                Group {
                    switch page {
                    case .start: start
                    case .general: general
                    case .guide: HowItWorksView(parts: GuideData.parts, signs: GuideData.signs)
                    case .news: WhatsNewView(releases: GuideData.releases)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                Divider()
                footer
            }
        }
        .frame(minWidth: 620, idealWidth: 620, minHeight: 460, idealHeight: 460)
    }

    private var shownFolder: String {
        var stale = false
        if let b = draft.destinationBookmark,
           let u = try? URL(resolvingBookmarkData: b, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &stale) { return u.path }
        return draft.destinationPath ?? MacModel.defaultDestination.path
    }

    private var start: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Hand Over lives in the menu bar at the top right of your screen, as a small tray symbol. It has no window of its own.").font(.body)
            VStack(alignment: .leading, spacing: 8) {
                startStep("1", "On the iPhone, share a picture or file and choose AMS Hand Over.")
                startStep("2", "It lands here in a folder for the day, under Downloads, Hand Over.")
                startStep("3", "Click the tray symbol to see the last files; drop a file on it to send it to the iPhone.")
            }
            Text("Can you not see the symbol? A crowded menu bar or a menu bar hider can cover it. Hand Over keeps working: files still arrive.")
                .font(.callout).foregroundStyle(.secondary)
            Spacer()
        }
        .padding(16)
    }

    private func startStep(_ n: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(n).font(.headline).foregroundStyle(.white).frame(width: 22, height: 22).background(Circle().fill(Palette.guide))
            Text(text)
        }
    }

    private var general: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label { Text("Received files go to").font(.headline) } icon: { Image(systemName: "folder") }.foregroundStyle(Palette.folder)
            HStack(spacing: 8) {
                Text(shownFolder).font(.body).lineLimit(1).truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("settings.folder")
                Button("Choose…") { choose() }.buttonStyle(FullColourStyle(tint: Palette.folder)).accessibilityIdentifier("settings.choose")
                Button("Default") { draft.destinationPath = nil; draft.destinationBookmark = nil }.buttonStyle(QuietStyle())
            }
            Divider()
            Toggle("Open at login", isOn: $draft.openAtLogin).accessibilityIdentifier("settings.login")
            Toggle("Quiet sound when something arrives", isOn: $draft.soundOnArrival).accessibilityIdentifier("settings.sound")
            Divider()
            HStack(spacing: 6) {
                Image(systemName: model.problem == nil ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(model.problem == nil ? Palette.delivered : Palette.problem)
                Text(model.problem ?? "Watching the inbox.").font(.body)
            }
            Spacer()
            Text("AMS Hand Over \(Guide.versionLine)").font(.subheadline).foregroundStyle(.secondary)
                .accessibilityIdentifier("settings.version")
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

    static func show(model: MacModel, page: SettingsPage = .general) {
        window?.close()
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: 460), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "AMS Hand Over"
        w.isReleasedWhenClosed = false
        w.contentView = NSHostingView(rootView: SettingsView(model: model, close: { [weak w] in w?.close() }, page: page))
        w.center()
        window = w
        NSApp.setActivationPolicy(.regular)   // a Dock icon while the window is open
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { _ in
            NSApp.setActivationPolicy(.accessory)
        }
        NSApp.activate(ignoringOtherApps: true)
        w.makeKeyAndOrderFront(nil)
    }
}

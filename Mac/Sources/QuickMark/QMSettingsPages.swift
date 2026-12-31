import SwiftUI
import AppKit
import QuickMarkCore

struct QMGeneralPage: View {
    @AppStorage(AppSettings.saveKey) private var save = false
    @AppStorage(AppSettings.soundKey) private var sound = true
    @AppStorage(AppSettings.copyAtOnceKey) private var copyAtOnce = true
    @AppStorage(AppSettings.borderKey) private var border = false
    @AppStorage(AppSettings.aidSizeKey) private var aidSize = true
    @AppStorage(AppSettings.aidCrosshairKey) private var aidCross = false
    @AppStorage(AppSettings.aidMagnifierKey) private var aidMagnifier = false
    @AppStorage(AppSettings.languageKey) private var language = TextLanguage.automatic.rawValue
    @State private var allowed = ScreenAccess.allowed
    @AppStorage(BeautyBackground.key) private var beauty = BeautyBackground.grey.rawValue
    @AppStorage(QuickSend.nameKey) private var qsName = "Anna"
    @AppStorage(QuickSend.addressKey) private var qsAddress = ""
    @AppStorage(AppSettings.barKeysKey) private var barKeys = true
    @AppStorage(CaptureCursor.pointerKey) private var pointerCm = 2.0
    @State private var barMoved = AppSettings.barPlace != nil
    @State private var saveFolder = AppSettings.chosenFolder?.path ?? AppSettings.defaultFolder.path

    var body: some View {
        Form {
            Section {
                Toggle("Copy each picture at once (Esc, then \u{2318}V pastes it, with your marks)", isOn: $copyAtOnce).accessibilityIdentifier("set-copy-at-once")
                Toggle("Soft sound and a tick when copied", isOn: $sound).accessibilityIdentifier("set-sound")
                Toggle("Also save a PNG in the Save folder (below)", isOn: $save).accessibilityIdentifier("set-save")
                Toggle("Thin edge and soft shadow round the finished picture", isOn: $border).accessibilityIdentifier("set-border")
                Text("The picture always goes on the clipboard when you press Copy. The window stays open until Esc.").font(.caption).foregroundStyle(.secondary)
            } header: { Text("When you copy").foregroundStyle(QMPalette.app) }
            Section {
                HStack(spacing: 8) {
                    Text(saveFolder).lineLimit(1).truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("set-save-folder")
                    Button("Choose\u{2026}") { chooseSaveFolder() }.buttonStyle(.borderedProminent).tint(QMPalette.app)
                        .accessibilityIdentifier("set-save-folder-choose")
                    Button("Default") {
                        UserDefaults.standard.removeObject(forKey: AppSettings.saveFolderBookmarkKey)
                        saveFolder = AppSettings.defaultFolder.path
                    }.accessibilityIdentifier("set-save-folder-default")
                    Button { AppSettings.showFolderInFinder() } label: { Label("Show in Finder", systemImage: "folder") }
                        .help("Opens the Save folder in the Finder")
                        .accessibilityIdentifier("set-save-folder-show")
                }
                Text("\u{2318}S (or the Save symbol beside Copy) saves the picture as a PNG here. Default: Downloads, Quick Mark. Show in Finder opens this folder.").font(.caption).foregroundStyle(.secondary)
            } header: { Label("Save (\u{2318}S) puts pictures in", systemImage: "folder").foregroundStyle(QMPalette.app) }
            Section {
                Toggle("Show the grey keys beside the symbols", isOn: $barKeys).accessibilityIdentifier("set-bar-keys")
                ForEach(BarButton.allCases) { b in BarButtonToggle(button: b) }
                Text("Tools in the top row").font(.subheadline.weight(.semibold)).padding(.top, 4)
                ForEach(Tool.allCases.filter(\.hasBarSwitch)) { t in BarToolToggle(tool: t) }
                HStack {
                    Text(barMoved ? "You moved the bar; it opens there." : "The bar opens under the picture.").foregroundStyle(.secondary)
                    Spacer()
                    if barMoved {
                        Button("Put it back under the picture") { AppSettings.barPlace = nil; barMoved = false }.accessibilityIdentifier("set-bar-place")
                    }
                }
                .onAppear { barMoved = AppSettings.barPlace != nil }
                Text("A button or tool you switch off still works with its key. Select, Save, Copy and Close always show. Drag the dotted handle at the bar\u{2019}s left end to move it.").font(.caption).foregroundStyle(.secondary)
            } header: { Text("The marking bar").foregroundStyle(QMPalette.arrow) }
            Section {
                Picker("Background", selection: $beauty) {
                    ForEach(BeautyBackground.allCases) { b in Text(b.title).tag(b.rawValue) }
                }
                .accessibilityIdentifier("set-beauty")
                Text("Beautify (the sparkles in the marking bar) puts the picture on this colour, with rounded corners and a soft shadow.").font(.caption).foregroundStyle(.secondary)
            } header: { Text("Beautify").foregroundStyle(QMPalette.pen) }
            Section {
                quickSendBox("Name on the button", $qsName, example: "For example Anna", id: "set-qs-name")
                quickSendBox("Phone number or email in Messages", $qsAddress, example: "For example +46 70 123 45 67", id: "set-qs-address")
                Text("\u{201C}Send to \(qsName.isEmpty ? "Anna" : qsName)\u{201D} opens Messages with the marked picture and this person filled in; you press Send there.").font(.caption).foregroundStyle(.secondary)
            } header: { Text("Quick send").foregroundStyle(QMPalette.text) }
            Section {
                Toggle("Show the size in pixels", isOn: $aidSize).accessibilityIdentifier("set-aid-size")
                Toggle("Crosshair lines", isOn: $aidCross).accessibilityIdentifier("set-aid-cross")
                Toggle("Magnifier next to the pointer", isOn: $aidMagnifier).accessibilityIdentifier("set-aid-magnifier")
            } header: { Text("While you drag an area").foregroundStyle(QMPalette.arrow) }
            Section {
                HStack { Text("Distance from the cross"); Slider(value: $pointerCm, in: 0.5...4, step: 0.5); Text(String(format: "%.1f cm", pointerCm)).monospacedDigit().frame(width: 56, alignment: .trailing) }
                    .accessibilityIdentifier("set-pointer-cm")
                HStack(spacing: 10) {
                    Text("Preview").foregroundStyle(.secondary)
                    Image(nsImage: { _ = pointerCm; return CaptureCursor.for(.area).image }())
                        .padding(4).background(RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.18)))
                        .accessibilityIdentifier("set-pointer-preview")
                }
                Text("The green sign on the capture pointer sits this far down and to the right of the cross. It shows at the next capture.").font(.caption).foregroundStyle(.secondary)
            } header: { Text("Capture pointer").foregroundStyle(QMPalette.app) }
            Section {
                Picker("Language of the text", selection: $language) {
                    ForEach(TextLanguage.allCases, id: \.rawValue) { Text($0.title).tag($0.rawValue) }
                }
                .accessibilityIdentifier("set-language")
                Text("Text capture reads the words on this Mac, copies them, and can translate them to English or Swedish.").font(.caption).foregroundStyle(.secondary)
            } header: { Text("Text capture").foregroundStyle(QMPalette.text) }
            Section {
                HStack {
                    if allowed {
                        Label("The Mac allows AMS Hand Over Mac to see the screen", systemImage: "checkmark.circle").foregroundStyle(QMPalette.ok)
                    } else {
                        Label("The Mac does not allow it yet", systemImage: "exclamationmark.triangle").foregroundStyle(QMPalette.amber)
                        Spacer()
                        Button("Open System Settings") { _ = CGRequestScreenCaptureAccess(); ScreenAccess.openSettings() }
                    }
                }
                .onAppear { allowed = ScreenAccess.allowed }
            } header: { Text("Screen Recording permission").foregroundStyle(QMPalette.box) }
        }
        .formStyle(.grouped)
    }

    /// The name on the left, the box beside it; typing starts at the box's left edge.
    private func quickSendBox(_ name: String, _ text: Binding<String>, example: String, id: String) -> some View {
        LabeledContent(name) {
            TextField(name, text: text, prompt: Text(example)).labelsHidden().textFieldStyle(.seen)
                .multilineTextAlignment(.leading).frame(width: 240).accessibilityIdentifier(id)
        }
    }

    private func chooseSaveFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true; panel.canChooseFiles = false; panel.canCreateDirectories = true
        panel.prompt = "Choose"; panel.message = "Choose the folder where \u{2318}S saves pictures."
        guard panel.runModal() == .OK, let url = panel.url,
              let b = try? url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil) else { return }
        UserDefaults.standard.set(b, forKey: AppSettings.saveFolderBookmarkKey)
        saveFolder = url.path
    }
}

/// A box that records the next key combination you press.
private struct KeyRecorder: View {
    let action: CaptureAction
    @State private var combo: KeyCombo
    @State private var recording = false
    @State private var message = ""
    @State private var monitor: Any?
    @State private var isTaken = false

    init(action: CaptureAction) { self.action = action; _combo = State(initialValue: AppSettings.combo(action)) }

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack {
                Button { recording ? stop() : start() } label: {
                    Text(recording ? "Press the new keys…" : KeyWords.name(combo))
                        .font(.body.monospaced())
                        .frame(minWidth: 130)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 4).fill(QMPalette.app.opacity(recording ? 0.35 : 0.15)))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("key-\(action.rawValue)")
            }
            if !message.isEmpty { Text(message).font(.caption).foregroundStyle(QMPalette.amber) }
            if isTaken && !recording {
                Label(CaptureRules.takenKeyNote(keyName: KeyWords.name(combo)), systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(QMPalette.amber)
                    .multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("key-taken-\(action.rawValue)")
            }
        }
        .onAppear { isTaken = HotKeyStatus.taken.contains(action) }
        .onReceive(NotificationCenter.default.publisher(for: .captureKeysTakenChanged)) { _ in isTaken = HotKeyStatus.taken.contains(action) }
        .onReceive(NotificationCenter.default.publisher(for: .keysChanged)) { _ in combo = AppSettings.combo(action); isTaken = HotKeyStatus.taken.contains(action) }
        .onDisappear { stop() }
    }

    private func start() {
        message = ""
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            if e.keyCode == 53 { stop(); return nil }   // Esc leaves it as it was
            let c = KeyWords.combo(from: e)
            guard c.isUsable else { message = "Use ⌃, ⌥ or ⌘ together with the key."; return nil }
            if let other = KeyRule.conflict(c, for: action, in: AppSettings.allCombos) {
                message = "\(KeyWords.name(c)) already starts “\(other.title)”."; return nil
            }
            AppSettings.setCombo(c, for: action)
            combo = c
            message = ""
            stop()
            return nil
        }
    }

    private func stop() {
        recording = false
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
    }
}

struct QMKeysPage: View {
    var body: some View {
        Form {
            Section {
                ForEach(CaptureAction.allCases, id: \.rawValue) { a in
                    LabeledContent(a.title) { KeyRecorder(action: a) }
                }
                Button("Back to the standard keys") { AppSettings.resetKeys() }.accessibilityIdentifier("keys-reset")
                Text("Click a box, then press the new keys. They work in every app. Esc leaves a box as it was.").font(.caption).foregroundStyle(.secondary)
            } header: { Text("Keys that work in every app").foregroundStyle(QMPalette.app) }
        }
        .formStyle(.grouped)
    }
}

/// One switch per bottom-row button of the marking bar, with the button's own symbol.
private struct BarButtonToggle: View {
    let button: BarButton
    @AppStorage private var on: Bool
    init(button: BarButton) { self.button = button; _on = AppStorage(wrappedValue: true, AppSettings.barButtonKey(button)) }
    var body: some View {
        Toggle(isOn: $on) { Label(button.title, systemImage: button.symbol) }
            .accessibilityIdentifier("set-bar-\(button.rawValue)")
    }
}

/// One switch per tool of the marking bar's top row (Select always shows), with the tool's own symbol and colour.
private struct BarToolToggle: View {
    let tool: Tool
    @AppStorage private var on: Bool
    init(tool: Tool) { self.tool = tool; _on = AppStorage(wrappedValue: true, AppSettings.barToolKey(tool)) }
    var body: some View {
        Toggle(isOn: $on) { Label { Text(tool.title) } icon: { Image(systemName: tool.symbol).foregroundStyle(tool.paletteColour) } }
            .accessibilityIdentifier("set-bar-tool-\(tool.rawValue)")
    }
}

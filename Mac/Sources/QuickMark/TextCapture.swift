import SwiftUI
import AppKit
import Vision
import Translation
import NaturalLanguage
import QuickMarkCore

/// Reads the words out of a picture on this Mac (Apple's Vision, no network).
enum TextReader {
    static func read(_ image: CGImage, language: TextLanguage, completion: @escaping (String) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            let supported = (try? request.supportedRecognitionLanguages()) ?? []
            let langs = TextCaptureRule.recognitionLanguages(language, supported: supported)
            if langs.isEmpty { request.automaticallyDetectsLanguage = true } else { request.recognitionLanguages = langs }
            let handler = VNImageRequestHandler(cgImage: image, options: [:])
            try? handler.perform([request])
            let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            DispatchQueue.main.async { completion(lines.joined(separator: "\n")) }
        }
    }

    static func detectedLanguage(of text: String) -> String? {
        NLLanguageRecognizer.dominantLanguage(for: text)?.rawValue
    }
}

struct TextResultView: View {
    let original: String
    let close: () -> Void
    @State private var shown: String
    @State private var config: TranslationSession.Configuration?
    @State private var translated = false
    @State private var note = ""

    init(text: String, close: @escaping () -> Void) {
        original = text
        self.close = close
        _shown = State(initialValue: text)
    }

    private var target: String { TextCaptureRule.translationTarget(detected: TextReader.detectedLanguage(of: original)) }
    private var targetName: String { target == "sv" ? "Swedish" : "English" }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if original.isEmpty {
                Label("No words found in that area", systemImage: "exclamationmark.triangle").foregroundStyle(QMPalette.amber)
            } else {
                Label(translated ? "Translated to \(targetName)" : "Copied to the clipboard", systemImage: translated ? "globe" : "checkmark.circle")
                    .font(.subheadline).foregroundStyle(translated ? QMPalette.guide : QMPalette.ok)
                ScrollView {
                    Text(shown).font(.body).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: min(140, max(40, CGFloat(original.split(separator: "\n", omittingEmptySubsequences: false).count) * 21 + 8)))
                .accessibilityIdentifier("text-result")
            }
            if !note.isEmpty { Text(note).font(.caption).foregroundStyle(QMPalette.amber) }
            HStack {
                Button { copy() } label: { Label("Copy", systemImage: "doc.on.doc") }
                    .buttonStyle(MainButtonStyle()).disabled(original.isEmpty)
                    .accessibilityIdentifier("text-copy")
                Button { translate() } label: { Label("Translate to \(targetName)", systemImage: "globe") }
                    .disabled(original.isEmpty)
                    .accessibilityIdentifier("text-translate")
                Spacer()
                Button("Close", action: close).keyboardShortcut(.cancelAction).accessibilityIdentifier("text-close")
            }
        }
        .padding(12)
        .frame(width: 380)
        .translationTask(config) { session in
            do {
                let r = try await session.translate(original)
                await MainActor.run { shown = r.targetText; translated = true; note = ""; copy() }
            } catch {
                await MainActor.run { note = "The Mac could not translate this. Check Settings, General, Language & Region, Translation Languages." }
            }
        }
    }

    private func copy() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(shown, forType: .string)
    }

    private func translate() {
        note = ""
        if config == nil {
            config = TranslationSession.Configuration(source: nil, target: Locale.Language(identifier: target))
        } else {
            config?.target = Locale.Language(identifier: target)
            config?.invalidate()
        }
    }
}

final class TextPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Reads the text, puts it on the clipboard, shows it in a small box.
final class TextCaptureController {
    private var panel: TextPanel?

    func show(image: CGImage, near rect: NSRect, language: TextLanguage, then: (() -> Void)? = nil) {
        TextReader.read(image, language: language) { [weak self] text in
            guard let self else { return }
            if !text.isEmpty {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
                if AppSettings.sound { NSSound(named: "Tink")?.play() }
            }
            self.present(text, near: rect)
            then?()
        }
    }

    func present(_ text: String, near rect: NSRect) {
        panel?.orderOut(nil)
        let host = NSHostingView(rootView: TextResultView(text: text, close: { [weak self] in self?.panel?.orderOut(nil); self?.panel = nil }))
        host.setFrameSize(host.fittingSize)
        let p = TextPanel(contentRect: NSRect(origin: .zero, size: host.fittingSize), styleMask: [.titled, .closable, .utilityWindow], backing: .buffered, defer: false)
        p.title = "Text from the picture"
        p.contentView = host
        p.level = .floating
        p.isReleasedWhenClosed = false
        let screen = NSScreen.screens.first { $0.frame.intersects(rect) } ?? NSScreen.main ?? NSScreen.screens[0]
        let vis = screen.visibleFrame
        var x = rect.midX - p.frame.width / 2
        x = min(max(x, vis.minX + 6), vis.maxX - p.frame.width - 6)
        var y = rect.minY - p.frame.height - 10
        if y < vis.minY + 6 { y = rect.maxY + 10 }
        if y + p.frame.height > vis.maxY - 6 { y = vis.midY - p.frame.height / 2 }
        p.setFrameOrigin(NSPoint(x: x, y: y))
        NSApp.activate(ignoringOtherApps: true)
        p.makeKeyAndOrderFront(nil)
        panel = p
    }
}

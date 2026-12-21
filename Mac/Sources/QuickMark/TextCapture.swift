import SwiftUI
import AppKit
import Vision
import Translation
import NaturalLanguage
import QuickMarkCore

/// Reads the words (and any QR code) out of a picture on this Mac (Apple's Vision, no network).
enum TextReader {
    static func read(_ image: CGImage, language: TextLanguage, completion: @escaping (String, [String]) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            let supported = (try? request.supportedRecognitionLanguages()) ?? []
            let langs = TextCaptureRule.recognitionLanguages(language, supported: supported)
            if langs.isEmpty { request.automaticallyDetectsLanguage = true } else { request.recognitionLanguages = langs }
            let handler = VNImageRequestHandler(cgImage: image, options: [:])
            let qrRequest = VNDetectBarcodesRequest()
            qrRequest.symbologies = [.qr]
            // Text first, on its own: a failing QR search can never take the words with it.
            try? handler.perform([request])
            try? handler.perform([qrRequest])
            let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            var codes: [String] = []
            for b in qrRequest.results ?? [] {
                if let c = b.payloadStringValue, !c.isEmpty, !codes.contains(c) { codes.append(c) }
            }
            DispatchQueue.main.async { completion(lines.joined(separator: "\n"), codes) }
        }
    }

    static func detectedLanguage(of text: String) -> String? {
        NLLanguageRecognizer.dominantLanguage(for: text)?.rawValue
    }
}

struct TextResultView: View {
    let original: String
    let codes: [String]
    let close: () -> Void
    @State private var shown: String
    @State private var config: TranslationSession.Configuration?
    @State private var translated = false
    @State private var note = ""

    init(text: String, codes: [String] = [], close: @escaping () -> Void) {
        original = text
        self.codes = codes
        self.close = close
        _shown = State(initialValue: text)
    }

    @State private var target = "en"
    @State private var shownTarget = "en"
    @State private var originalOnClipboard = false
    private var detected: String { TextReader.detectedLanguage(of: original) ?? "" }
    private var targetName: String { target == "sv" ? "Swedish" : target == "de" ? "German" : "English" }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if original.isEmpty && codes.isEmpty {
                Label("No words found in that area", systemImage: "exclamationmark.triangle").foregroundStyle(QMPalette.amber)
            } else if original.isEmpty {
                Label("QR code copied to the clipboard", systemImage: "checkmark.circle")
                    .font(.subheadline).foregroundStyle(QMPalette.ok)
            } else {
                Label(translated ? "Translated to \(shownTarget == "sv" ? "Swedish" : shownTarget == "de" ? "German" : "English")" : "Copied to the clipboard", systemImage: translated ? "globe" : "checkmark.circle")
                    .font(.subheadline).foregroundStyle(translated ? QMPalette.guide : QMPalette.ok)
                ScrollView {
                    Text(shown).font(.body).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: min(140, max(40, CGFloat(original.split(separator: "\n", omittingEmptySubsequences: false).count) * 21 + 8)))
                .accessibilityIdentifier("text-result")
            }
            ForEach(Array(codes.enumerated()), id: \.offset) { i, code in
                VStack(alignment: .leading, spacing: 4) {
                    Label("QR code", systemImage: "qrcode").font(.subheadline).foregroundStyle(QMPalette.guide)
                    Text(code).font(.body).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("qr-content-\(i)")
                    HStack {
                        if let url = CaptureRules.openableLink(code) {
                            Button { NSWorkspace.shared.open(url) } label: { Label("Open link", systemImage: "safari") }
                                .buttonStyle(MainButtonStyle())
                                .accessibilityIdentifier("qr-open-\(i)")
                        }
                        Button { let pb = NSPasteboard.general; pb.clearContents(); pb.setString(code, forType: .string) } label: { Label("Copy", systemImage: "doc.on.doc") }
                            .accessibilityIdentifier("qr-copy-\(i)")
                    }
                }
            }
            if translated {
                // 0.47/0.48: swap what is on the clipboard between the original words and the translation.
                Button {
                    originalOnClipboard.toggle()
                    let pb = NSPasteboard.general; pb.clearContents(); pb.setString(originalOnClipboard ? original : shown, forType: .string)
                    note = originalOnClipboard ? "The original words are on the clipboard." : "The translation is on the clipboard."
                } label: { Label(originalOnClipboard ? "Copy the translation again" : "Copy the original instead", systemImage: "doc.on.doc") }
                    .accessibilityIdentifier("text-copy-original")
            }
            if !note.isEmpty { Text(note).font(.caption).foregroundStyle(QMPalette.amber) }
            HStack {
                if !original.isEmpty || codes.isEmpty {
                    Text("Translate:").font(.subheadline).foregroundStyle(.secondary)
                    // 0.46: no Copy button (the words are copied already); Translate to English is always offered, Swedish beside it.
                    Button { translate(to: "en") } label: { Label("English", systemImage: "globe") }.fixedSize()
                        .buttonStyle(MainButtonStyle()).disabled(original.isEmpty || detected.hasPrefix("en") || (translated && shownTarget == "en"))
                        .accessibilityIdentifier("text-translate-en")
                    Button { translate(to: "de") } label: { Label("German", systemImage: "globe") }.fixedSize()
                        .disabled(original.isEmpty || detected.hasPrefix("de") || (translated && shownTarget == "de"))
                        .accessibilityIdentifier("text-translate-de")
                    Button { translate(to: "sv") } label: { Label("Swedish", systemImage: "globe") }.fixedSize()
                        .disabled(original.isEmpty || detected.hasPrefix("sv") || (translated && shownTarget == "sv"))
                        .accessibilityIdentifier("text-translate-sv")
                }
                Spacer()
                Button("Close", action: close).keyboardShortcut(.cancelAction).accessibilityIdentifier("text-close")
            }
        }
        .padding(12)
        .frame(width: 540)
        .translationTask(config) { session in
            do {
                let r = try await session.translate(original)
                await MainActor.run { shown = r.targetText; translated = true; shownTarget = target; note = ""; originalOnClipboard = false; copy() }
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

    private func translate(to code: String) {
        note = ""
        target = code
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
        TextReader.read(image, language: language) { [weak self] text, codes in
            guard let self else { return }
            // The words win the clipboard; with only a QR code, its content goes there.
            let forClipboard = !text.isEmpty ? text : (codes.first ?? "")
            if !forClipboard.isEmpty {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(forClipboard, forType: .string)
                if AppSettings.sound { NSSound(named: "Tink")?.play() }
            }
            self.present(text, codes: codes, near: rect)
            then?()
        }
    }

    func present(_ text: String, codes: [String] = [], near rect: NSRect) {
        panel?.orderOut(nil)
        let host = NSHostingView(rootView: TextResultView(text: text, codes: codes, close: { [weak self] in self?.panel?.orderOut(nil); self?.panel = nil }))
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

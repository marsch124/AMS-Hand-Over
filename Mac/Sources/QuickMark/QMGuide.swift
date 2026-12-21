import SwiftUI
import AppKit

// "How it works", "Signs in this app" and "What's new" of AMS Quick Mark. Everything to edit is in `QMGuideData`:
// `parts` (one picture and three one-sentence lines per part), `signs` and `releases` (newest first).
// Pictures go in App/Resources/QMGuide/ as "<name>-day.png" and "<name>-night.png"; until they exist a placeholder shows.

enum QMGuide {
    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.3" }
    static var build: String { Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "5" }
}

struct QMGuidePart: Identifiable {
    var id: String { title }
    let title: String
    let symbol: String
    let colour: Color
    let picture: String
    /// 3 to 7 lines, one sentence each (shown with plain dots: the pictures carry no numbered circles).
    let lines: [String]
}

struct QMGuideSign: Identifiable {
    enum Sample { case symbol(String, Color), dot(Color), ring(Color), square(Color), frame(Color) }
    let id = UUID()
    let sample: Sample
    let meaning: String
}

struct QMRelease: Identifiable {
    var id: String { version }
    let version: String
    let date: String
    let sections: [(heading: String, items: [String])]
}

enum QMGuideData {
    static let parts: [QMGuidePart] = [
        QMGuidePart(title: "Capture an area", symbol: "viewfinder", colour: QMPalette.app, picture: "guide-capture", lines: [
            "Press ⌃ ⌥ Q, or type capture in AMS Launch Mate: the screen freezes and dims.",
            "An open pop-up menu or list stays in the picture, as with ⌘⇧4.",
            "Drag over what you want; its size in pixels shows.",
            "Esc cancels; Repeat last area (⌃ ⌥ R) takes the same spot again.",
            "Hold Space while you drag to move the frame instead of growing it.",
        ]),
        QMGuidePart(title: "Window or whole screen", symbol: "macwindow", colour: QMPalette.guide, picture: "guide-window", lines: [
            "Press ⌃ ⌥ W and click a window: it is taken whole.",
            "Press ⌃ ⌥ F for the whole screen the pointer is on.",
            "Esc cancels, also when another app has the keyboard.",
            "Open picture… in the menu (or drop one on the icon) marks a picture you have.",
        ]),
        QMGuidePart(title: "Mark it", symbol: "pencil.tip.crop.circle", colour: QMPalette.arrow, picture: "guide-mark", lines: [
            "Tools are symbols with their key beside them (V H Z A R L P T N C B); rest the pointer on one to read what it does.",
            "Each tool has its own colour dot, thickness symbol and options; keys 1 to 6 pick the colour and 7 8 9 the thickness.",
            "Every capture is copied at once: press Esc and paste with \u{2318}V \u{2014} Esc copies your marks too.",
            "A new picture opens with Counter (numbers) picked; after one mark the tool stays; Esc goes back to Select.",
            "Settings, Quick Mark, The marking bar chooses which tools show; a tool you switch off still works with its key.",
            "Text (T): click and type; the box starts small and grows with your words.",
            "Turn \u{21BA} \u{21BB} in the Text options, or keys [ and ], turn text (and a selected box) in 15\u{00B0} steps; the box you type in turns too.",
            "Text: Outline puts an edge round the letters; Recent puts in words you typed before; your Text choices stay for the next picture.",
            "Pen (P): Pen or Marker \u{2014} Marker is a wide see-through stroke, like a highlighter, yellow at first.",
            "Counter (N): 1 2 3, A B C, Tick (green) or Cross (red).",
            "Focus (F): Spotlight darkens all but a frame; Magnifier shows a spot twice as big in a round lens.",
            "Magnifier: drag from the spot to where the lens goes; a thin line joins them. A click or a short drag puts the lens on the spot.",
        ]),
        QMGuidePart(title: "Hide what is private", symbol: "eye.slash", colour: QMPalette.hide, picture: "guide-hide", lines: [
            "Hide (B, brown): drag over a name, a number or a face.",
            "Pick Mosaic (blocks), Blur (soft) or Solid (a black bar) in the Hide options.",
            "A magnifier over it shows it hidden too.",
            "Select moves, resizes, duplicates or removes it; it is in every copy, save and send.",
        ]),
        QMGuidePart(title: "Select, move, crop", symbol: "cursorarrow", colour: QMPalette.crop, picture: "guide-select", lines: [
            "Select (Esc or V): click a mark, drag to move, handles resize and turn it.",
            "While you move a mark, a thin blue line shows when it lines up with another; hold \u{2318} to move freely.",
            "Delete removes the mark; a colour in the bar changes it.",
            "Double-click a text to change its words; \u{2318}Return or Esc finishes (the words stay); Turn turns it at once.",
            "With a text selected, the sizes hide from the bar: its round handle makes it bigger or smaller.",
            "A magnifier beside its spot: drag the lens and the spot stays; drag the round handle at the line\u{2019}s end to pick another spot.",
            "Crop (C), or drag the picture's edges inward; ⌘Z undoes, ⇧⌘Z redoes.",
        ]),
        QMGuidePart(title: "Zoom and pan", symbol: "plus.magnifyingglass", colour: QMPalette.news, picture: "guide-zoom", lines: [
            "Zoom (Z): click to zoom in, Option-click out, drag a frame to zoom to it; pinch, \u{2318}+ and \u{2318}\u{2212} work in every tool.",
            "Pan (H), or hold Space and drag: moves the picture: when zoomed in, the view; at normal size, the whole picture window.",
            "\u{2318}0 shows the whole picture again; the grey badge shows the zoom.",
        ]),
        QMGuidePart(title: "Curved arrow", symbol: "arrow.up.right", colour: QMPalette.arrow, picture: "guide-curve", lines: [
            "Every arrow is a curve: draw it, then select it.",
            "Drag the orange handle in the middle to bend it more, the other way, or flat.",
            "The blue handles at the ends move the tail and the tip.",
        ]),
        QMGuidePart(title: "Copies, straight lines, style", symbol: "square.on.square", colour: QMPalette.pen, picture: "guide-copies", lines: [
            "Option-drag a mark to copy it; \u{2318}D duplicates the selected mark.",
            "Hold Shift while drawing an arrow or line: straight, in 5\u{00B0} steps.",
            "Style menu: save the colours and options under a name and put them back in one click.",
        ]),
        QMGuidePart(title: "Timer, scrolling, recording", symbol: "timer", colour: QMPalette.crop, picture: "guide-capture-more", lines: [
            "Timer capture (menu): area or full screen after 1, 3 or 5 seconds.",
            "Scrolling capture: drag an area, scroll slowly, press Done for one tall picture.",
            "Record an area: a video until Stop; it lands in Movies, Hand Over.",
            "Then a small panel offers Show in Finder, Send to iPhone and Copy; Finder no longer opens by itself.",
        ]),
        QMGuidePart(title: "Beautify, history, sending", symbol: "sparkles", colour: QMPalette.app, picture: "guide-send-more", lines: [
            "Switch on Beautify (sparkles): background, rounded corners and a soft shadow round the picture.",
            "Recent pictures (menu): the newest 40, marked or not, with their marks still editable.",
            "Pictures \u{203A} Hand Over history keeps them as PNG files; AMS Launch Mate shows them when you type hist.",
            "To iPhone Photos saves it on the phone; Send to Anna opens Messages with the picture.",
        ]),
        QMGuidePart(title: "History", symbol: "clock.arrow.circlepath", colour: QMPalette.app, picture: "", lines: [
            "Press \u{2303} \u{2325} H in any app, or choose Open history in the menu, to open the History window.",
            "It shows your newest 40 captures, 4 in a row, newest first, each with its time.",
            "Type words in the search field: only pictures that have those words in them stay.",
            "Arrow keys move the choice; Return copies the picture and closes; \u{2318}Return opens it to change its marks.",
            "Space shows the chosen picture big (when the search is empty); Esc closes.",
        ]),
        QMGuidePart(title: "Read text", symbol: "text.viewfinder", colour: QMPalette.text, picture: "guide-text", lines: [
            "Press ⌃ ⌥ Ö and drag over words: they are read on this Mac.",
            "The words go on the clipboard and show in a small box.",
            "Translate to English (or to Swedish) changes them; Esc closes the box.",
            "A QR code in the area is read too: its content shows with Copy, and Open link for a web address.",
        ]),
        QMGuidePart(title: "Copy, send, drag out", symbol: "doc.on.doc", colour: QMPalette.done, picture: "guide-after", lines: [
            "Right end of the bottom row: Save \u{2318}S, Copy \u{2318}C, Close \u{2318}W; the window stays open after Copy and Save.",
            "Save puts a PNG in Downloads, Quick Mark; Settings, Quick Mark page picks another folder.",
            "Rest the pointer on any symbol to read its name, key and what it does.",
            "Drag the dotted handle to move the bar; Settings, Quick Mark chooses which buttons show.",
            "The see-through tab on the bar\u{2019}s top right names the app: AMS Hand Over app + Quick Mark.",
            "Pin (\u{2318}P) keeps the finished picture floating above all windows; drag it, resize it, right-click to close.",
        ]),
        QMGuidePart(title: "Info box", symbol: "text.bubble", colour: QMPalette.info, picture: "guide-info", lines: [
            "Press I, then drag from the thing to where the box should sit, and type.",
            "A click instead of a drag puts a box without a line.",
            "Select it to move it; drag the dot to point elsewhere, the round corner handle to resize.",
        ]),
        QMGuidePart(title: "Keys", symbol: "keyboard", colour: QMPalette.pen, picture: "guide-keys", lines: [
            "Settings, Keys: six keys that work in every app (the sixth, \u{2303} \u{2325} H, opens History); ⌘, or the gear opens Settings from the marking window.",
            "Click a box and press the new keys; ⌃, ⌥ or ⌘ must be in them.",
            "A key that another one already uses is refused with a note.",
            "An amber triangle under a key means another app uses it already, so it does nothing until you change it.",
        ]),
    ]

    static let signs: [QMGuideSign] = [
        QMGuideSign(sample: .symbol("arrow.up.right", QMPalette.arrow), meaning: "A tool's own colour: Arrow red, Rectangle orange, Line black, Pen green, Text blue, Info box coral (its boxes start orange), Counter pink, Crop indigo. Its marks start in that colour."),
        QMGuideSign(sample: .dot(QMPalette.arrow), meaning: "The colour dot in the bar: the colour of the next mark (or the selected mark); press it to change."),
        QMGuideSign(sample: .frame(.blue), meaning: "A dashed blue frame with handles: the selected mark."),
        QMGuideSign(sample: .ring(.orange), meaning: "Orange round handle in the middle of an arrow: drag it to bend the arrow."),
        QMGuideSign(sample: .symbol("character.cursor.ibeam", Color(nsColor: QMPalette.appNS)), meaning: "Pointer while capturing: a cross with a green text sign = Read text, a green dashed frame = Capture area, a green window = Capture window."),
        QMGuideSign(sample: .symbol("record.circle", .red), meaning: "Red dot with a time: an area is being recorded; Stop ends it."),
        QMGuideSign(sample: .symbol("sparkles", QMPalette.app), meaning: "Sparkles: Beautify; with a green frame it is on, and the copied picture gets a background, rounded corners and a shadow."),
        QMGuideSign(sample: .frame(QMPalette.app), meaning: "A frame round a symbol in the bar: chosen or switched on (the chosen tool keeps its own colour; Beautify is green)."),
        QMGuideSign(sample: .square(.blue), meaning: "Square handle: drag to resize. Round handle: drag an end point, or the size of text and counters."),
        QMGuideSign(sample: .dot(Color.green), meaning: "Green round handle above a mark: drag to turn it; text and boxes turn in 15\u{00B0} steps."),
        QMGuideSign(sample: .symbol("ruler", Color.blue), meaning: "Thin blue line across the picture while you move a mark: it lines up with another mark there."),
        QMGuideSign(sample: .symbol("checkmark.circle.fill", QMPalette.ok), meaning: "Green circle with a tick, red circle with a cross: stamps from Counter, for right and wrong."),
        QMGuideSign(sample: .symbol("scope", QMPalette.focus), meaning: "Darker picture round a bright frame: a Spotlight. A ringed circle: a Magnifier, showing a spot twice as big \u{2014} the spot under it, or the one its thin line and dot point to."),
        QMGuideSign(sample: .symbol("arrow.clockwise", QMPalette.text), meaning: "Turn arrows in the Text options: turn text 15\u{00B0} left or right; the number between them is the turn now."),
        QMGuideSign(sample: .frame(.white), meaning: "A white frame with darker picture outside: the crop; what is darker will be cut away."),
        QMGuideSign(sample: .symbol("cursorarrow.click", QMPalette.arrow), meaning: "\u{201C}Selected\u{201D} next to the tool name: the settings in the framed box change the mark you clicked."),
        QMGuideSign(sample: .frame(QMPalette.app), meaning: "Green see-through tab on top of the marking bar: the app\u{2019}s name, AMS Hand Over app + Quick Mark. It does nothing when pressed."),
        QMGuideSign(sample: .symbol("text.bubble", QMPalette.info), meaning: "A see-through box with words and a thin line ending in a dot: an Info box; the dot is the thing it explains."),
        QMGuideSign(sample: .symbol("1.circle", QMPalette.counter), meaning: "A numbered (or lettered) circle: a Counter mark; the next one carries the next number."),
        QMGuideSign(sample: .symbol("lineweight", Color.secondary), meaning: "The line symbol in the bar: the thickness of the next mark (or the selected mark); press it to change."),
        QMGuideSign(sample: .ring(Color.secondary), meaning: "An empty circle in that place, while Counter is chosen: the size of the next numbered circle (or the selected one): Small, Medium or Large; a bigger ring means a bigger circle."),
        QMGuideSign(sample: .symbol("doc.on.doc", QMPalette.app), meaning: "Symbol with two sheets: Copy. It turns green with a tick for two seconds, and the green \u{201C}Copied\u{201D} pill shows: the picture is on the clipboard."),
        QMGuideSign(sample: .symbol("arrow.uturn.backward", QMPalette.undo), meaning: "Purple Undo and Redo: step back or forward; grey when there is nothing to step to."),
        QMGuideSign(sample: .symbol("rectangle.and.hand.point.up.left", Color.secondary), meaning: "A small picture under a hand: drag the finished picture out of the window from here."),
        QMGuideSign(sample: .symbol("line.3.horizontal", Color.secondary), meaning: "Dotted handle at the left end of the bar: drag it to move the bar; double-click puts it back under the picture."),
        QMGuideSign(sample: .symbol("gearshape", Color.secondary), meaning: "Gear in the bar: Settings, on the Quick Mark page."),
        QMGuideSign(sample: .symbol("text.bubble", Color.secondary), meaning: "The small label under the bar: what the symbol under the pointer does."),
        QMGuideSign(sample: .dot(QMPalette.general), meaning: "A thin blue edge round the picture: where the area ends (it is not in the picture)."),
        QMGuideSign(sample: .frame(QMPalette.app), meaning: "Green frame while you choose a window: the window you would take."),
        QMGuideSign(sample: .symbol("plus.magnifyingglass", Color.secondary), meaning: "White crosshair lines and the round loupe while you drag: aids you can switch off in General."),
        QMGuideSign(sample: .symbol("checkmark.circle", QMPalette.ok), meaning: "Green tick: allowed, or text copied."),
        QMGuideSign(sample: .symbol("command", Color.secondary), meaning: "Small grey letters beside a symbol: its key (⌘ = Command, ⇧ = Shift)."),
        QMGuideSign(sample: .symbol("exclamationmark.triangle", QMPalette.amber), meaning: "Orange triangle or note: not allowed yet, or something to fix (for example a key already in use)."),
        QMGuideSign(sample: .symbol("exclamationmark.triangle.fill", QMPalette.amber), meaning: "Amber triangle in Settings, Keys and in the menu: another app uses this capture key already, so it does nothing until you change it."),
        QMGuideSign(sample: .symbol("eye.slash", QMPalette.hide), meaning: "Brown eye with a line: the Hide tool; what you drag over becomes a mosaic that cannot be read."),
        QMGuideSign(sample: .symbol("pin", Color.secondary), meaning: "Pin: keeps the finished picture floating above all windows; \u{201C}Pinned\u{201D} shows when it is done."),
        QMGuideSign(sample: .symbol("qrcode", QMPalette.guide), meaning: "QR code block in the text box: the content of a QR code found in the area."),
    ]

    /// Newest first. A new version goes at the top.
    static let releases: [QMRelease] = [
        QMRelease(version: "0.3", date: "6 December 2026", sections: [
            ("New", [
                "A welcome window opens every time Quick Mark starts, with a Start page: four steps (press the capture keys, drag a frame, mark it, Copy). Before, the app opened nothing and gave no hint how it works.",
                "The Start page has a switch \u{201C}Show this window when Quick Mark starts\u{201D} (on).",
                "The menu bar symbol now asks the Mac for a place near the right edge, so a full menu bar no longer pushes it behind the notch. Before, on a full bar it was out of sight.",
                "Quick Mark now checks where the Mac put its menu bar symbol; if it is pushed out of sight, the Start page opens by itself and says so in orange.",
                "While a Quick Mark window is open the app shows in the Dock, so it is never invisible; it goes back to the menu bar only when the window closes.",
            ]),
            ("Changed", [
                "The Start page names the keys you have set, and says what to do when the menu bar symbol is covered by a crowded menu bar or a menu bar hider: the capture keys still work.",
            ]),
        ]),
        QMRelease(version: "0.2", date: "5 December 2026", sections: [
            ("New: tools", [
                "Rectangle (R): outline by default; options See-through fill (its slider sets how strong, 0–100 %) and Rounded corners (on from the start); with rounded corners on, the Corner slider sets how round (2–80 points). It replaces the old Box (B).",
                "Line (L): a straight line; options Dashed and end caps Plain, Dot or Bar.",
                "Pen (P): freehand, smoothed so a shaky hand gives a clean curve.",
                "Counter (N): numbered circles 1, 2, 3 in order, or letters A, B, C; you can change the start number. The circle symbol next to the colour sets the size: Small, Medium or Large (keys 7 8 9); your last choice stays. ⌘Z takes a circle away and the next number steps back.",
                "Text (T) now has a coloured background box, Bold, \u{201C}Size follows picture\u{201D} and a size picker S, M, L.",
                "Crop (C): drag a frame on the picture, then drag its handles or edges; also in Select you can drag the picture's own edges inward. \u{201C}Reset crop\u{201D} brings it all back.",
                "Select (Esc or V): click a mark, drag to move it, use the handles to resize and turn it, Delete removes it, arrow keys nudge it, a colour in the bar changes it afterwards.",
                "After one mark the tool stays; Esc goes back to Select, then lets go of the mark, then closes.",
                "Each tool remembers its own colour (six colours: red, orange, yellow, green, blue, black); Arrow starts red, Rectangle orange, Text blue. Three thicknesses: thin, medium, thick. Each tool also remembers its last size, even after a restart: pick Small for numbered circles once and every new circle is small.",
                "Redo (⇧⌘Z) and an Undo button in the bar; undo goes back through everything, also moving and cropping.",
            ]),
            ("New: capture", [
                "Four keys that work in every app: Capture area (⌃ ⌥ Q), Capture window (⌃ ⌥ W), Capture full screen (⌃ ⌥ F) and Text capture (⌃ ⌥ Ö); plus Repeat last area (⌃ ⌥ R). You can change every one in Settings, Keys.",
                "Window capture: click a window and it is taken whole, without its shadow.",
                "Text capture: drag over words; they are read on this Mac (no internet), copied, and shown in a small box with Translate to English and Translate to Swedish (no Copy button: they are already copied). Translation uses Apple's own translation. Language: English, Swedish, German or Automatic.",
                "Open picture… in the menu bar, or drop a picture on the menu bar icon, to mark a picture you already have.",
                "While you drag an area: size in pixels, crosshair lines and a magnifier; each can be switched in Settings.",
                "The last five pictures are in the menu; click one to open it again.",
            ]),
            ("New: after you are done", [
                "Copy (Return) puts the picture on the clipboard, shows a green \u{201C}Copied\u{201D} tick and plays a soft sound (switch off in Settings). The window stays open until Esc. Since 0.24 a new capture is already on the clipboard when it shows, and Esc copies changed marks before it closes (Settings: \u{201C}Copy each picture at once\u{201D}).",
                "Send to iPhone hands the picture to the app AMS Hand Over on this Mac; if it is not installed you get a plain message.",
                "Save (\u{2318}S) puts a PNG in your Save folder: Downloads, Quick Mark, or the folder you choose in Settings, Quick Mark page, where Show in Finder opens it.",
                "Drag picture: drag the finished picture out of the window into Mail, Notes or Slack.",
                "Setting: a thin edge and a soft shadow round the finished picture (off from the start).",
            ]),
            ("Changed", [
                "Saving a PNG with every Done is now OFF from the start; Done is now called Copy and does not close the window. Switch it on in Settings, General.",
                "The app's colour is now light green: main button, headings and the tick; blue is only used for the Text tool and the edge round the picture.",
                "The toolbar has three rows: tools, options of the tool, and what to do with the picture.",
                "Settings has a new page, Keys. How it works has seven parts with a picture each, and Signs in this app lists every mark and colour.",
                "A picture taken in 0.1 and the old key ⌃ ⌥ Q work as before.",
            ]),
            ("Fixed", [
                "The size label while dragging now shows pixels (what the picture really has), not points.",
                "A full-screen picture can now be marked over the menu bar.",
            ]),
        ]),
        QMRelease(version: "0.1", date: "5 December 2026", sections: [
            ("New", [
                "First version: mark an area of the screen, draw an arrow, a box or a text on it, and copy the picture.",
                "Key ⌃ ⌥ Q (or Capture in the menu bar) dims the screen; you drag a rectangle.",
                "The area opens in a small window at the same place, with a toolbar: Arrow, Box, Text, four colours, Undo, Cancel, Done.",
                "Keys: A, B, T pick the tool; Return or ⌘C is Done; Esc is Cancel; ⌘Z is Undo.",
                "Text is typed in place: Enter is a new line, ⌘Return or a click outside finishes it.",
                "Done copies the picture to the clipboard and saves a PNG in Pictures, Quick Mark (switch off in Settings, General).",
                "Settings: General, How it works (with Signs in this app), What's new.",
            ]),
        ]),
    ]
}

// MARK: - Views

private struct QMGuidePicture: View {
    let part: QMGuidePart
    @Environment(\.colorScheme) private var scheme
    @State private var big = false

    private var image: NSImage? {
        let file = "\(part.picture)-\(scheme == .dark ? "night" : "day")"
        return Bundle.main.url(forResource: file, withExtension: "png").flatMap { NSImage(contentsOf: $0) }
    }

    var body: some View {
        if let img = image {
            Button { big = true } label: {
                VStack(spacing: 4) {
                    Image(nsImage: img).resizable().scaledToFit().frame(maxHeight: 150)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.15)))
                    Text("Click to see it bigger").font(.caption.weight(.semibold)).foregroundStyle(part.colour)
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(Capsule().fill(part.colour.opacity(0.14)))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .help("Click for a bigger picture")
            .accessibilityIdentifier("guide-picture-\(part.picture)")
            .sheet(isPresented: $big) {
                VStack(spacing: 8) {
                    Image(nsImage: img).resizable().scaledToFit().frame(maxWidth: 900, maxHeight: 640)
                    Button("Done") { big = false }.keyboardShortcut(.cancelAction).buttonStyle(MainButtonStyle())
                        .accessibilityIdentifier("guide.viewer.done")
                }
                .padding(12)
            }
        }
        // No picture: a part without its own screen, lines only.
    }
}

struct QMGuideView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(QMGuideData.parts) { part in
                    VStack(alignment: .leading, spacing: 4) {
                        Label(part.title, systemImage: part.symbol).font(.headline).foregroundStyle(part.colour)
                        QMGuidePicture(part: part)
                        // Plain dots: these pictures carry no numbered circles, so the lines carry no numbers either.
                        ForEach(Array(part.lines.enumerated()), id: \.offset) { _, line in
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Circle().fill(part.colour).frame(width: 5, height: 5).offset(y: -2)
                                Text(line).font(.body).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Label("Signs in this app", systemImage: "signpost.right").font(.headline).foregroundStyle(QMPalette.guide)
                    ForEach(QMGuideData.signs) { sign in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            sample(sign.sample).frame(width: 24)
                            Text(sign.meaning).font(.body)
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func sample(_ s: QMGuideSign.Sample) -> some View {
        switch s {
        case .symbol(let name, let c): Image(systemName: name).foregroundStyle(c)
        case .dot(let c): Circle().fill(c).frame(width: 8, height: 8)
        case .ring(let c): Circle().stroke(c, lineWidth: 2).frame(width: 14, height: 14)
        case .square(let c): Rectangle().fill(.white).overlay(Rectangle().stroke(c, lineWidth: 1.5)).frame(width: 9, height: 9)
        case .frame(let c): Rectangle().stroke(c, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])).frame(width: 16, height: 12)
        }
    }
}

struct QMWhatsNewView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(QMGuideData.releases) { r in
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Version \(r.version)  \u{00B7}  \(r.date)").font(.headline).foregroundStyle(QMPalette.news)
                        ForEach(Array(r.sections.enumerated()), id: \.offset) { _, sec in
                            Text(sec.heading).font(.subheadline.bold())
                            ForEach(sec.items, id: \.self) { Text("\u{2022}  \($0)").font(.body) }
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

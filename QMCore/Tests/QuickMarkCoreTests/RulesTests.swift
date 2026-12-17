import XCTest
@testable import QuickMarkCore

final class RulesTests: XCTestCase {
    /// 1, 2, 3 in order; ⌘Z (restoring the saved copy) steps the next number back; letters and a changed start work.
    func testCounterNumberingAndUndo() {
        var c = CounterSequence()
        XCTAssertEqual([c.take(), c.take(), c.take()], ["1", "2", "3"])
        let before = c
        XCTAssertEqual(c.take(), "4")
        c = before   // undo
        XCTAssertEqual(c.take(), "4")
        var l = CounterSequence(style: .letters, start: 25)
        XCTAssertEqual([l.take(), l.take(), l.take()], ["Y", "Z", "AA"])
        c.setStart(10)
        XCTAssertEqual(c.take(), "10")
    }

    /// Dot: a circle of 1.5 × the width on the end. Bar: square to the line, 4 × the width long, centred on the end.
    func testLineCapGeometry() {
        let dot = Geometry.capShape(.dot, end: MarkPoint(10, 0), other: MarkPoint(0, 0), strokeWidth: 4)
        XCTAssertEqual(dot, .dot(centre: MarkPoint(10, 0), radius: 6))
        guard case let .bar(a, b) = Geometry.capShape(.bar, end: MarkPoint(10, 0), other: MarkPoint(0, 0), strokeWidth: 4) else { return XCTFail() }
        XCTAssertEqual(a.x, 10, accuracy: 0.001); XCTAssertEqual(b.x, 10, accuracy: 0.001)
        XCTAssertEqual(abs(a.y - b.y), 16, accuracy: 0.001)
        XCTAssertEqual(Geometry.capShape(.none, end: MarkPoint(1, 1), other: MarkPoint(0, 0), strokeWidth: 4), .none)
    }

    /// A crop stays inside the picture, never gets tiny, and converts to pixels on a Retina picture.
    func testCropRect() {
        let bounds = (width: 300.0, height: 200.0)
        let r = CropRule.rect(from: MarkPoint(-20, 250), to: MarkPoint(100, 50), bounds: bounds)
        XCTAssertEqual(r?.x, 0); XCTAssertEqual(r?.y, 50); XCTAssertEqual(r?.width, 100); XCTAssertEqual(r?.height, 150)
        XCTAssertNil(CropRule.rect(from: MarkPoint(5, 5), to: MarkPoint(10, 90), bounds: bounds))
        let d = CropRule.drag(.left, current: (50, 50, 100, 100), to: MarkPoint(400, 0), bounds: bounds)
        XCTAssertEqual(d.x, 134, accuracy: 0.001)   // stops 16 before the right side
        XCTAssertEqual(d.width, 16, accuracy: 0.001)
        let px = CropRule.pixelRect((x: 50, y: 25, width: 100, height: 50), pointSize: (300, 200), pixelSize: (600, 400))
        XCTAssertEqual([px.x, px.y, px.width, px.height], [100, 50, 200, 100])
    }

    /// Automatic or an unknown language → empty list (the reader works it out); a known one → its code. Target flips for English.
    func testTextCaptureLanguageChoice() {
        let supported = ["en-US", "de-DE", "sv-SE"]
        XCTAssertEqual(TextCaptureRule.recognitionLanguages(.automatic, supported: supported), [])
        XCTAssertEqual(TextCaptureRule.recognitionLanguages(.swedish, supported: supported), ["sv-SE"])
        XCTAssertEqual(TextCaptureRule.recognitionLanguages(.swedish, supported: ["en-US"]), [])
        XCTAssertEqual(TextCaptureRule.translationTarget(detected: "sv"), "en")
        XCTAssertEqual(TextCaptureRule.translationTarget(detected: "en"), "sv")
    }

    /// 0.19: Text capture starts on ⌃⌥Ö (key code 41), never ⌃⌥T (17, AMS Text Mate's fixed key) or ⌃⌥Ä/⌃⌥Z (Dictation Companion).
    func testTextCaptureKeyAvoidsOtherApps() {
        XCTAssertEqual(KeyRule.defaults[.text], KeyCombo(keyCode: 41, modifiers: KeyCombo.control | KeyCombo.option))
        let otherApps = [17, 39, 6, 8, 2, 40, 46, 35]   // T Text Mate, Ä Z Dictation, C Calendar, D Deck, K Shortcuts, M P Mic Check
        for (_, c) in KeyRule.defaults { XCTAssertFalse(otherApps.contains(c.keyCode) && c.modifiers == 3, "\(c.keyCode)") }
        XCTAssertEqual(Set(KeyRule.defaults.values.map(\.keyCode)).count, KeyRule.defaults.count)
    }

    /// The same key twice is a conflict; a key without ⌃ ⌥ ⌘ is not usable; text follows the picture width.
    func testKeyConflictAndTextSize() {
        var keys = KeyRule.defaults
        XCTAssertNil(KeyRule.conflict(KeyRule.defaults[.area]!, for: .area, in: keys))
        keys[.window] = keys[.area]
        XCTAssertEqual(KeyRule.conflict(keys[.area]!, for: .area, in: keys), .window)
        XCTAssertFalse(KeyCombo(keyCode: 12, modifiers: KeyCombo.shift).isUsable)
        XCTAssertEqual(TextSizing.points(.medium, followsPicture: false, pictureWidth: 1600), 18)
        XCTAssertEqual(TextSizing.points(.medium, followsPicture: true, pictureWidth: 1600), 36, accuracy: 0.001)
        // 0.37: two smaller sizes, smallest first in the picker.
        XCTAssertEqual(TextSize.allCases.map(\.letter), ["XXS", "XS", "S", "M", "L"])
        XCTAssertEqual(TextSize.xxsmall.basePoints, 8)
        XCTAssertEqual(TextSize.xsmall.basePoints, 11)
    }

    /// 0.20: links from AMS Launch Mate. A file or a foreign link is never taken for one.
    func testTimerCaptureOffersOneThreeFiveSeconds() {
        XCTAssertEqual(TimerCapture.seconds, [1, 3, 5])
        XCTAssertEqual(TimerCapture.title(fullScreen: false, seconds: 1), "Area in 1 second")
        XCTAssertEqual(TimerCapture.title(fullScreen: true, seconds: 5), "Full screen in 5 seconds")
        XCTAssertEqual(TimerCapture.tag(fullScreen: false, seconds: 1) % 100, 1)
        XCTAssertGreaterThanOrEqual(TimerCapture.tag(fullScreen: true, seconds: 3), 200)
    }

    func testHandOverLinks() {
        XCTAssertEqual(HandOverLink.parse(URL(string: "amshandover://capture/area")!), .capture(.area))
        XCTAssertEqual(HandOverLink.parse(URL(string: "AMSHandOver://capture")!), .capture(.area))
        XCTAssertEqual(HandOverLink.parse(URL(string: "amshandover://capture/window")!), .capture(.window))
        XCTAssertEqual(HandOverLink.parse(URL(string: "amshandover://capture/full")!), .capture(.fullScreen))
        XCTAssertEqual(HandOverLink.parse(URL(string: "amshandover://capture/text")!), .capture(.text))
        XCTAssertEqual(HandOverLink.parse(URL(string: "amshandover://capture/repeat")!), .capture(.repeatArea))
        XCTAssertEqual(HandOverLink.parse(URL(string: "amshandover://open")!), .open)
        XCTAssertNil(HandOverLink.parse(URL(string: "amshandover://capture/everything")!))
        XCTAssertNil(HandOverLink.parse(URL(string: "amshandover://remove")!))
        XCTAssertNil(HandOverLink.parse(URL(fileURLWithPath: "/tmp/capture/area")))
        XCTAssertNil(HandOverLink.parse(URL(string: "https://capture/area")!))
    }

    /// 0.24: history links, file names and keeping the folder in step.
    func testShotHistory() {
        XCTAssertEqual(HandOverLink.parse(URL(string: "amshandover://history/Screenshot%202026-12-09%20at%2007.12.33.png")!),
                       .history("Screenshot 2026-12-09 at 07.12.33.png"))
        XCTAssertEqual(HandOverLink.parse(URL(string: "amshandover://history/")!), .openHistory)   // 0.25: no file name = the window
        XCTAssertNil(HandOverLink.parse(URL(string: "amshandover://history/a/b.png")!))
        let utc = TimeZone(identifier: "UTC")!
        XCTAssertEqual(ShotHistory.fileName(for: Date(timeIntervalSince1970: 0), timeZone: utc), "Screenshot 1970-01-01 at 00.00.00.png")
        let index = ["Shot.png": "A", "Shot 2.png": "B"]
        XCTAssertEqual(ShotHistory.freeName("Shot.png", session: "A", index: index), "Shot.png")
        XCTAssertEqual(ShotHistory.freeName("Shot.png", session: "C", index: index), "Shot 3.png")
        let p = ShotHistory.prune(index: index, liveSessions: ["B"])
        XCTAssertEqual(p.index, ["Shot 2.png": "B"])
        XCTAssertEqual(p.remove, ["Shot.png"])
    }
}

final class CaptureRules021Tests: XCTestCase {
    /// 0.21: only http and https addresses with a host may be opened; a moved frame keeps its size and stays on its screen; the taken-key words.
    func testCutFromFrozenScreen() {
        // A Retina screen 1440 x 900 points (2880 x 1800 pixels); a second screen to its right.
        let main = CGRect(x: 0, y: 0, width: 1440, height: 900)
        XCTAssertEqual(CaptureRules.pixelRect(of: CGRect(x: 100, y: 700, width: 200, height: 100), inScreen: main, imageWidth: 2880, imageHeight: 1800),
                       CGRect(x: 200, y: 200, width: 400, height: 200))
        let right = CGRect(x: 1440, y: 0, width: 1920, height: 1080)
        XCTAssertEqual(CaptureRules.pixelRect(of: CGRect(x: 1440, y: 980, width: 100, height: 100), inScreen: right, imageWidth: 1920, imageHeight: 1080),
                       CGRect(x: 0, y: 0, width: 100, height: 100))
        XCTAssertEqual(CaptureRules.pixelRect(of: CGRect(x: 1400, y: 0, width: 100, height: 50), inScreen: main, imageWidth: 2880, imageHeight: 1800),
                       CGRect(x: 2800, y: 1700, width: 80, height: 100))
        XCTAssertNil(CaptureRules.pixelRect(of: CGRect(x: 2000, y: 0, width: 50, height: 50), inScreen: main, imageWidth: 2880, imageHeight: 1800))
    }

    func testLinkFrameAndTakenKey() {
        XCTAssertEqual(CaptureRules.openableLink("https://example.com/a?b=1")?.host, "example.com")
        XCTAssertNotNil(CaptureRules.openableLink(" http://example.org "))
        XCTAssertNil(CaptureRules.openableLink("file:///etc/hosts"))
        XCTAssertNil(CaptureRules.openableLink("tel:+4612345"))
        XCTAssertNil(CaptureRules.openableLink("https://"))
        XCTAssertNil(CaptureRules.openableLink("javascript:alert(1)"))
        XCTAssertNil(CaptureRules.openableLink("hello world https://x.com"))
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let moved = CaptureRules.movedFrame(CGRect(x: 100, y: 100, width: 300, height: 200), by: CGSize(width: 50, height: -20), within: screen)
        XCTAssertEqual(moved, CGRect(x: 150, y: 80, width: 300, height: 200))
        let edge = CaptureRules.movedFrame(CGRect(x: 600, y: 100, width: 300, height: 200), by: CGSize(width: 500, height: -500), within: screen)
        XCTAssertEqual(edge, CGRect(x: 700, y: 0, width: 300, height: 200))
        XCTAssertTrue(CaptureRules.takenKeyNote(keyName: "\u{2303}\u{2325}F").hasPrefix("Another app uses \u{2303}\u{2325}F already."))
    }
}

final class EditorLaneRulesTests: XCTestCase {
    func testHideBlockSize() {
        XCTAssertEqual(HideRule.blockSize(pictureWidth: 1200, pictureHeight: 800), 13)   // 800 / 60
        XCTAssertEqual(HideRule.blockSize(pictureWidth: 300, pictureHeight: 4000), 10)    // never under 10
        XCTAssertEqual(HideRule.blockSize(pictureWidth: 300, pictureHeight: 400), 10)
        XCTAssertEqual(HideRule.blockSize(pictureWidth: 1170, pictureHeight: 2532), 19)
        XCTAssertEqual(HideRule.blockSize(pictureWidth: 4032, pictureHeight: 3024), 50)
        let c = HideRule.cells(x: 25, y: 5, width: 30, height: 10, block: 10, pictureWidth: 100, pictureHeight: 100)
        XCTAssertEqual(c?.cols, 2...5)
        XCTAssertEqual(c?.rows, 0...1)
    }
    func testTextEditPinAndBarWidth() {
        XCTAssertEqual(TextEditRule.outcome(old: "Hi", typed: "  "), .remove)
        XCTAssertEqual(TextEditRule.outcome(old: "Hi", typed: "Hi\n"), .unchanged)
        XCTAssertEqual(TextEditRule.outcome(old: "Hi", typed: "Hello"), .change("Hello"))
        let s = PinRule.size(picture: (1000, 500), screen: (1440, 900))
        XCTAssertEqual(s.w, 576, accuracy: 0.01); XCTAssertEqual(s.h, 288, accuracy: 0.01)
        XCTAssertEqual(PinRule.size(picture: (200, 100), screen: (1440, 900)).w, 200)
        let all = BarWidth.width(showKeys: true, toolCount: 11, buttonKeyChars: [2, 3, 3, 2, 0, 2, 0, 2, 2])
        let noKeys = BarWidth.width(showKeys: false, toolCount: 11, buttonKeyChars: [2, 3, 3, 2, 0, 2, 0, 2, 2])
        let fewer = BarWidth.width(showKeys: true, toolCount: 5, buttonKeyChars: [2, 3, 3, 2, 0, 2, 0, 2, 2])
        XCTAssertLessThan(noKeys, all); XCTAssertLessThanOrEqual(fewer, all)
    }

    /// 0.23: Shift snaps to 5 degrees steps (was 45 degrees), length kept.
    func testShiftSnapsToFiveDegrees() {
        let a = MarkPoint(0, 0)
        let q = Geometry.snapped(from: a, to: MarkPoint(100, 12))   // about 6.8 degrees -> 5 degrees
        XCTAssertEqual(atan2(q.y, q.x) * 180 / .pi, 5, accuracy: 0.001)
        XCTAssertEqual((q.x * q.x + q.y * q.y).squareRoot(), (100.0 * 100 + 144).squareRoot(), accuracy: 0.001)
        let flat = Geometry.snapped(from: a, to: MarkPoint(100, 2))
        XCTAssertEqual(flat.y, 0, accuracy: 0.001)
    }

    func testHistoryRules() {
        XCTAssertEqual(KeyRule.defaults[.history], KeyCombo(keyCode: 4, modifiers: KeyCombo.control | KeyCombo.option))
        XCTAssertEqual(CaptureAction.allCases.count, 6)
        XCTAssertEqual(HandOverLink.parse(URL(string: "amshandover://history")!), .openHistory)
        XCTAssertEqual(HandOverLink.parse(URL(string: "amshandover://history/")!), .openHistory)
        XCTAssertEqual(HandOverLink.parse(URL(string: "amshandover://history/a%20b.png")!), .history("a b.png"))
        XCTAssertEqual(HistoryRules.words("  Mail  ÄR "), ["mail", "ar"])
        XCTAssertTrue(HistoryRules.fits(text: "Your order from Mailbox\nÄr på väg", words: ["mail", "ar pa"].flatMap { $0.split(separator: " ").map(String.init) }))
        XCTAssertFalse(HistoryRules.fits(text: "Your order", words: ["order", "mail"]))
        XCTAssertTrue(HistoryRules.fits(text: "anything", words: []))
        let long = String(repeating: "word ", count: 20) + "Mailbox " + String(repeating: "tail ", count: 20)
        let cut = HistoryRules.excerpt(text: long, words: ["mail"])
        XCTAssertTrue(cut.hasPrefix("…") && cut.hasSuffix("…") && cut.contains("Mailbox"))
        XCTAssertEqual(HistoryRules.excerpt(text: "Short\ntext", words: ["text"]), "Short text")
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Stockholm")!
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 12))!
        XCTAssertEqual(HistoryRules.when(cal.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 7, minute: 52))!, now: now, calendar: cal), "Today 07:52")
        XCTAssertEqual(HistoryRules.when(cal.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 16, minute: 40))!, now: now, calendar: cal), "Yesterday 16:40")
        XCTAssertEqual(HistoryRules.when(cal.date(from: DateComponents(year: 2026, month: 12, day: 6, hour: 14, minute: 5))!, now: now, calendar: cal), "6 Dec 14:05")
        XCTAssertEqual(HistoryRules.move(0, by: -1, count: 5), 0)
        XCTAssertEqual(HistoryRules.move(3, by: 4, count: 5), 4)
        XCTAssertEqual(HistoryRules.move(0, by: 4, count: 0), 0)
    }

    /// 0.29: ⌘S saves into Downloads, Quick Mark by default; Save, Copy and Close sit together at the right end.
    func testSaveGoesToDownloadsBesideCopyAndClose() {
        XCTAssertTrue(SaveRules.defaultFolderPath.hasPrefix("Downloads/"))
        XCTAssertEqual(SaveRules.defaultFolderName, "Downloads, Quick Mark")
        XCTAssertEqual(SaveRules.rightEnd.map(\.key), ["\u{2318}S", "\u{2318}C", "\u{2318}W"])
    }

    /// 0.30: the Info box line leaves the side facing the point, or the nearest corner when the point is diagonal.
    func testInfoBoxLineStart() {
        let box = (x: 100.0, y: 100.0, w: 200.0, h: 40.0)
        XCTAssertEqual(InfoBoxRule.lineStart(box: box, tip: (50, 120)).x, 100); XCTAssertEqual(InfoBoxRule.lineStart(box: box, tip: (50, 120)).y, 120)
        XCTAssertEqual(InfoBoxRule.lineStart(box: box, tip: (200, 300)).x, 200); XCTAssertEqual(InfoBoxRule.lineStart(box: box, tip: (200, 300)).y, 140)
        XCTAssertEqual(InfoBoxRule.lineStart(box: box, tip: (20, 20)).x, 100); XCTAssertEqual(InfoBoxRule.lineStart(box: box, tip: (20, 20)).y, 100)
        XCTAssertTrue(InfoBoxRule.frost > 0 && InfoBoxRule.frost < 1, "the box must stay see-through")
    }

    /// 0.31: the bar's name tab names both, and stays see-through.
    func testAppNameTab() {
        XCTAssertEqual(AppNameTab.text, "AMS Hand Over app + Quick Mark")
        XCTAssertTrue(AppNameTab.opacity > 0.5 && AppNameTab.opacity < 1)
    }

    func testWindowTrimCutsSeeThroughSpaceBelow() {
        // 4 wide, 6 high: only the top 3 rows are the window, the rest is see-through.
        var a = [UInt8](repeating: 0, count: 24)
        for i in 0..<12 { a[i] = 255 }
        let kept = WindowTrim.contentBounds(alpha: a, width: 4, height: 6)
        XCTAssertEqual(kept, CGRect(x: 0, y: 0, width: 4, height: 3))
        let r = WindowTrim.trimmedRect(CGRect(x: 100, y: 100, width: 2, height: 3), imageWidth: 4, imageHeight: 6, kept: kept!)
        XCTAssertEqual(r, CGRect(x: 100, y: 101.5, width: 2, height: 1.5))   // top edge stays at 103
        XCTAssertNil(WindowTrim.contentBounds(alpha: [0, 0, 0, 0], width: 2, height: 2))
    }

    /// 0.33: Counter's three sizes: radius and circle sign grow together; a resized circle shows the nearest size.
    func testEachToolRemembersItsSize() {
        let d = UserDefaults(suiteName: "test.toolsize.\(UUID().uuidString)")!
        XCTAssertEqual(ToolSize.load("counter", from: d), .medium)
        ToolSize.save(.thin, for: "counter", to: d)
        ToolSize.save(.thick, for: "arrow", to: d)
        XCTAssertEqual(ToolSize.load("counter", from: d), .thin)
        XCTAssertEqual(ToolSize.load("arrow", from: d), .thick)
        XCTAssertEqual(ToolSize.load("pen", from: d), .medium)
    }

    func testCounterSizeCircleSign() {
        XCTAssertEqual(CounterSize.radii, [7, 9, 12])
        XCTAssertEqual(CounterSize.signDiameters, [7, 10, 13])
        XCTAssertEqual(CounterSize.names, ["Small", "Medium", "Large"])
        XCTAssertEqual(CounterSize.nearestIndex(radius: 11), 2)
        XCTAssertEqual(CounterSize.nearestIndex(radius: 6), 0)
        XCTAssertEqual(CounterSize.radius(9), 12)
    }

    func testMenuThumbnailIsLargeAndFitsItsRow() {
        XCTAssertEqual(MenuThumb.side(large: true), 48)
        XCTAssertEqual(MenuThumb.side(large: false), 20)
        XCTAssertEqual(MenuThumb.row(large: true), 54)
        XCTAssertEqual(MenuThumb.row(large: false), 26)
        XCTAssertEqual(MenuThumb.recentSide(large: true), 48)
        XCTAssertEqual(MenuThumb.recentSide(large: false), 28)
    }

    /// 0.41: a new picture opens with Numbers picked; Arrow only when the Counter is off the bar.
    func testStartToolIsNumbers() {
        XCTAssertEqual(StartTool.name(counterOnBar: true), "counter")
        XCTAssertEqual(StartTool.name(counterOnBar: false), "arrow")
    }

    /// 0.42: text turns in 15° steps; the empty typing box is small and grows with the words.
    func testTextTurnsIn15DegreeStepsAndBoxStartsSmall() {
        XCTAssertEqual(TextTurn.snapped(22), 15)
        XCTAssertEqual(TextTurn.snapped(23), 30)
        XCTAssertEqual(TextTurn.turned(0, by: 1), 15)
        XCTAssertEqual(TextTurn.turned(0, by: -1), -15)
        XCTAssertEqual(TextTurn.turned(180, by: 1), -165)
        XCTAssertEqual(TextTurn.turned(-165, by: -1), 180)
        XCTAssertEqual(TextTurn.label(-45), "-45\u{00B0}")
        XCTAssertEqual(TextBoxWidth.width(textWidth: 0, fontSize: 18, pad: 0, room: 900), 21.6, accuracy: 0.01)
        XCTAssertEqual(TextBoxWidth.width(textWidth: 100, fontSize: 18, pad: 4, room: 900), 112)
        XCTAssertEqual(TextBoxWidth.width(textWidth: 2000, fontSize: 18, pad: 4, room: 300), 300)
    }

    /// 0.43: marker width, hide styles, focus, stamps, remembered text choices, recent words, line-up guides.
    func testMarkingExtras() {
        XCTAssertEqual(MarkerRule.width(penPoints: 4), 16)
        XCTAssertEqual(HideStyle.allCases.map(\.title), ["Mosaic", "Blur", "Solid"])
        XCTAssertEqual(HideStyle.blurRadius(pictureWidth: 400, spotHeight: 20), 14)
        XCTAssertEqual(HideStyle.blurRadius(pictureWidth: 600, spotHeight: 90), 30)
        XCTAssertEqual(HideStyle.blurRadius(pictureWidth: 2400, spotHeight: 20), 40)
        XCTAssertEqual(FocusKind.allCases.map(\.title), ["Spotlight", "Magnifier"])
        XCTAssertEqual(StampKind.tick.label, "\u{2713}"); XCTAssertNil(StampKind.letters.label)
        let d = UserDefaults(suiteName: "qm-test-\(UUID().uuidString)")!
        XCTAssertEqual(TextChoices.load(from: d), TextChoices())
        var c = TextChoices(); c.box = true; c.size = "xsmall"; c.outline = true; c.save(to: d)
        XCTAssertEqual(TextChoices.load(from: d), c)
        var r = RecentWords.adding("Click here", to: [])
        r = RecentWords.adding("Wrong", to: r); r = RecentWords.adding("click HERE", to: r); r = RecentWords.adding("  ", to: r)
        XCTAssertEqual(r, ["click HERE", "Wrong"])
        XCTAssertEqual((1...12).reduce([String]()) { RecentWords.adding("w\($1)", to: $0) }.count, 8)
        let g = AlignGuide.snap(moving: [10, 50, 90], others: [[200, 240, 280], [93, 120, 147]], tolerance: 4)
        XCTAssertEqual(g?.shift, 3); XCTAssertEqual(g?.at, 93)
        XCTAssertNil(AlignGuide.snap(moving: [10, 50, 90], others: [[200, 240, 280]], tolerance: 4))
    }

    /// 0.44: a Magnifier beside its spot — a click or short drag puts it over the spot; a longer drag beside it, with a line.
    func testLensBesideItsSpot() {
        XCTAssertEqual(LensRule.place(spot: (100, 100), end: (100, 100)), .init(centre: (100, 100), radius: 30, beside: false))
        XCTAssertEqual(LensRule.place(spot: (100, 100), end: (140, 100)), .init(centre: (100, 100), radius: 40, beside: false))
        XCTAssertEqual(LensRule.place(spot: (100, 100), end: (300, 100)), .init(centre: (300, 100), radius: 60, beside: true))
        let a = LensRule.lineStart(centre: (300, 100), radius: 60, spot: (100, 100))
        XCTAssertEqual(a?.x, 240); XCTAssertEqual(a?.y, 100)
        XCTAssertNil(LensRule.lineStart(centre: (300, 100), radius: 60, spot: (280, 110)))
        let s = LensRule.spot(from: LensRule.spotText(x: 12.5, y: -3))
        XCTAssertEqual(s?.x, 12.5); XCTAssertEqual(s?.y, -3)
        XCTAssertNil(LensRule.spot(from: "nan,4")); XCTAssertNil(LensRule.spot(from: "7"))
        // Kept on the picture: a drag past the edge, and a picture too small for the lens.
        XCTAssertEqual(LensRule.place(spot: (100, 100), end: (390, -20), picture: (400, 300)).centre.x, 340)
        XCTAssertEqual(LensRule.place(spot: (100, 100), end: (390, -20), picture: (400, 300)).centre.y, 60)
        XCTAssertEqual(LensRule.place(spot: (10, 10), end: (90, 50), picture: (100, 80)).centre.x, 50)
        XCTAssertEqual(LensRule.onPicture((-5, 900), picture: (400, 300)).x, 0); XCTAssertEqual(LensRule.onPicture((-5, 900), picture: (400, 300)).y, 300)
    }
}

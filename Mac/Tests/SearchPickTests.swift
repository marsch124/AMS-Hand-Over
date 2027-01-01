import SwiftUI
import XCTest
final class SearchPickTests: XCTestCase {
    func testSearchPickFindsAndOrders() {
        let n = { (t: String) in PickSearch.hits(t, in: sample).map(\.name) }
        XCTAssertEqual(n("alp"), ["Alpha", "Alpine tent", "New Alpha"])
        XCTAssertEqual(n("creme"), ["Crème"]); XCTAssertEqual(n("ore"), ["Øre"]); XCTAssertEqual(n("GARDEN"), ["Beta"])
        XCTAssertEqual(n("tent alp"), ["Alpine tent"]); XCTAssertEqual(n("  ").first, "None"); XCTAssertEqual(n("qqq"), [])
        XCTAssertNil(PickSearch.newName("alpha ", in: sample)); XCTAssertEqual(PickSearch.newName(" Gamma ", in: sample), "Gamma")
    }
    /// "Automatic" stays on top, the languages keep their order, a language finds its voices.
    func testVoiceList() {
        let items = VoicePick.items(["German": [("de.a", "Anna")], "English": [("en.d", "Daniel, UK"), ("en.s", "Samantha, US")]])
        XCTAssertEqual(items.map(\.name), ["Automatic", "Daniel, UK", "Samantha, US", "Anna"])
        XCTAssertEqual(items.first?.id, "")
        XCTAssertEqual(PickSearch.hits("german", in: items).map(\.id), ["de.a"])
        XCTAssertEqual(PickSearch.hits("dan", in: items).map(\.id), ["en.d"])
        XCTAssertEqual(VoicePick.items([:]).map(\.name), ["Automatic"])
    }
    /// For looking at the list: drawn off the screen, no window.
    @MainActor func testPictureOfTheList() {
        let voices = ["English": (1...9).map { (id: "en\($0)", name: "Voice \($0), UK") }, "German": [(id: "de", name: "Anna")], "Swedish": [(id: "sv", name: "Alva")]]
        for (name, look) in [("day", NSAppearance.Name.aqua), ("night", .darkAqua)] {
            let v = NSHostingView(rootView: SearchPickList(items: VoicePick.items(voices), chosen: ["en2"], tint: .blue, key: "v", pick: { _ in }, close: {}))
            v.appearance = NSAppearance(named: look)
            v.frame = NSRect(x: 0, y: 0, width: 340, height: 400); v.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
            guard let r = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return XCTFail("no picture") }
            v.cacheDisplay(in: v.bounds, to: r)
            let a = XCTAttachment(data: r.representation(using: .png, properties: [:])!, uniformTypeIdentifier: "public.png"); a.name = name; a.lifetime = .keepAlways; add(a)
        }
    }
}
let names = ["Zürich note", "Alpha", "Beta", "Alpine tent", "Crème", "Øre", "New Alpha"] + (1...60).map { "Thing \($0)" }
let sample = [PickItem(id: -1, name: "None", pinned: true)] + names.enumerated().map { i, n in PickItem(id: i, name: n, detail: i == 2 ? "garden" : "", section: i < 7 ? "First" : "Many", symbol: "tag") }

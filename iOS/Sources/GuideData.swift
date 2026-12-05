import SwiftUI

enum GuideData {
    static let parts: [GuidePart] = [
        GuidePart(title: "Sending", symbol: "arrow.up.doc", colour: Palette.send, lines: [
            GuideLine("Tap Send files, then pick Files or Photos and Videos."),
            GuideLine("Pick as many as you like; each is copied into the iCloud outbox first."),
            GuideLine("The phone's own temporary copy is deleted only after the copy is checked."),
        ]),
        GuidePart(title: "Share sheet", symbol: "square.and.arrow.up", colour: Palette.folder, lines: [
            GuideLine("In any app, tap Share and choose Hand Over."),
            GuideLine("Files, pictures, web links and text all work."),
            GuideLine("Tap Send to hand it over, or Cancel to stop."),
        ]),
        GuidePart(title: "Sent list", symbol: "clock", colour: Palette.waiting, lines: [
            GuideLine("Every file you send shows in the Sent list."),
            GuideLine("Waiting: it is on its way and your Mac has not taken it yet."),
            GuideLine("Delivered: your Mac has it and says where it saved it."),
        ]),
    ]

    static let signs: [GuideSign] = [
        GuideSign(sample: .symbol("clock", Palette.waiting), meaning: "Orange clock: on its way, the Mac has not taken it yet."),
        GuideSign(sample: .symbol("checkmark.circle.fill", Palette.delivered), meaning: "Green tick: the Mac has the file."),
        GuideSign(sample: .symbol("exclamationmark.triangle.fill", Palette.problem), meaning: "Red triangle: something went wrong; the file was not sent and is still where it was."),
        GuideSign(sample: .words("Send files", Palette.send), meaning: "The big blue button: pick what to hand over."),
    ]

    static let releases: [Release] = [
        Release(version: "0.1", date: "5 December 2026", sections: [
            ("New", [
                "First version: send files, pictures, links and text from the iPhone to your Mac through iCloud Drive.",
                "Hand Over in the Share sheet of any app.",
                "A Sent list that shows Waiting or Delivered for every file.",
                "Plain-words messages when something goes wrong; nothing is deleted from the phone before the copy is checked.",
            ]),
        ]),
    ]
}

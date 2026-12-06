import SwiftUI

enum GuideData {
    static let parts: [GuidePart] = [
        GuidePart(title: "Send", symbol: "paperplane.fill", colour: Palette.send, lines: [
            GuideLine("Tap Send, then pick Photos and Videos or Files; pick as many as you like."),
            GuideLine("Photos go as the original. Over 100 MB the app asks first."),
            GuideLine("A bar shows how far a big file is; a failure is tried again quietly 3 times."),
        ]),
        GuidePart(title: "Mark", symbol: "pencil.tip.crop.circle", colour: Palette.news, lines: [
            GuideLine("Pick one picture and the Mark screen opens: Arrow, Box, Line, Pen, Text, Number, Crop."),
            GuideLine("Each tool has its own colour; pick another colour or one of 3 thicknesses."),
            GuideLine("Undo, or shake the phone. Send to Mac sends it in one tap."),
        ]),
        GuidePart(title: "Curved arrow, zoom", symbol: "arrow.up.right", colour: Palette.send, lines: [
            GuideLine("Every arrow is curved; tap it and drag the orange middle handle to bend it."),
            GuideLine("Straighten makes the selected arrow straight again."),
            GuideLine("Pinch to zoom, two fingers to move; Fit shows the whole picture."),
        ]),
        GuidePart(title: "Last screenshots", symbol: "photo.on.rectangle", colour: Palette.news, lines: [
            GuideLine("The strip shows your 5 newest screenshots."),
            GuideLine("Tap one to mark it and send it."),
            GuideLine("Press and hold to send it as it is."),
        ]),
        GuidePart(title: "Share sheet", symbol: "square.and.arrow.up", colour: Palette.folder, lines: [
            GuideLine("In any app, tap Share and choose Hand Over."),
            GuideLine("One picture: choose Mark to mark it first, or Send to send it as it is."),
            GuideLine("Text and web links land on the Mac clipboard."),
        ]),
        GuidePart(title: "Mac reachable?", symbol: "desktopcomputer", colour: Palette.delivered, lines: [
            GuideLine("The Mac tells the phone every minute that it is there."),
            GuideLine("Green tick: \"Mac last seen 2 min ago\". Orange clock: the Mac is away."),
            GuideLine("If it is away, files wait safely in iCloud until it is back."),
        ]),
        GuidePart(title: "Sent list", symbol: "clock", colour: Palette.waiting, lines: [
            GuideLine("Every file you send shows in the Sent list for 30 days."),
            GuideLine("Waiting: it is on its way and your Mac has not taken it yet."),
            GuideLine("Delivered: your Mac has it, and the list says what it is called there."),
        ]),
        GuidePart(title: "From your Mac", symbol: "arrow.down.doc", colour: Palette.folder, lines: [
            GuideLine("Drop a file on the Mac's menu bar icon and it shows here."),
            GuideLine("Tap it to open it, or use the share button."),
            GuideLine("Swipe left to remove it from the phone."),
        ]),
    ]

    static let signs: [GuideSign] = [
        GuideSign(sample: .symbol("circle", .orange), meaning: "Orange round handle in the middle of an arrow: drag it to bend the arrow."),
        GuideSign(sample: .words("Saved to Photos", Palette.delivered), meaning: "Under a file from the Mac: it is already in your Photos."),
        GuideSign(sample: .symbol("clock", Palette.waiting), meaning: "Orange clock in the Sent list: on its way, the Mac has not taken it yet."),
        GuideSign(sample: .symbol("checkmark.circle.fill", Palette.delivered), meaning: "Green tick in the Sent list: the Mac has the file. At the top: the Mac was seen a moment ago."),
        GuideSign(sample: .symbol("clock.badge.exclamationmark", Palette.waiting), meaning: "Orange clock at the top: the Mac has not been seen for a while; files wait in iCloud."),
        GuideSign(sample: .symbol("exclamationmark.triangle.fill", Palette.problem), meaning: "Red triangle: something went wrong; the file was not sent and is still where it was."),
        GuideSign(sample: .words("Send", Palette.send), meaning: "The big green button: pick what to hand over."),
        GuideSign(sample: .words("Number", Palette.news), meaning: "Mark: tap to place 1, 2, 3 ... Start at changes the first number; Letters A B C uses letters."),
        GuideSign(sample: .symbol("doc", Palette.folder), meaning: "Purple page: a file from your Mac."),
    ]

    static let releases: [Release] = [
        Release(version: "0.5", date: "6 December 2026", sections: [
            ("New", [
                "Arrows are now always curved, like on the Mac. Tap an arrow: an orange handle in the middle bends it, the blue handles move the ends. Before, arrows were straight only.",
                "Straighten: a button that makes the selected arrow straight again.",
                "Pinch to zoom (up to 8 times) and move the picture with two fingers; Fit shows the whole picture again. One finger still draws. The sent picture is always the whole picture.",
                "Mark from the share sheet: share one picture to Hand Over and choose Mark to mark it first, then Send. Before, the share sheet always sent at once. Other shares still go at once.",
                "Pictures the Mac sends with \u{201C}To iPhone Photos\u{201D} are saved straight into your Photos; the list says \u{201C}Saved to Photos\u{201D}. The first time, the iPhone asks once to allow adding to Photos.",
            ]),
        ]),
        Release(version: "0.2", date: "5 December 2026", sections: [
            ("New", [
                "Mark, then send in one go: pick a picture and a Mark screen opens with Arrow, Box, Line, Pen (smoothed), Text, Number and Crop. Each tool has its own colour, 3 thicknesses, Undo (button, shake or Command-Z). Send to Mac sends it in one tap.",
                "Number tool: 1, 2, 3 ..., change the number it starts at, or switch to letters A, B, C.",
                "A strip of your 5 newest screenshots on the main screen: tap one to mark and send it, press and hold to send it as it is.",
                "\"Mac reachable?\" line: the Mac tells the phone every minute it is there, and the phone shows \"Mac last seen 2 min ago\".",
                "From your Mac: files dropped on the Mac's menu bar icon show in a list on the phone; tap to open, or share.",
                "A progress bar while a big file goes, and a question (Send or Cancel) before anything over 100 MB.",
                "A failed send is tried again quietly 3 times before the phone shows an error in plain words.",
                "Photos and screenshots are sent as the original file. Screenshots are flagged so the Mac names them by date.",
                "Text and web links shared to Hand Over go straight onto the Mac clipboard.",
            ]),
            ("Changed", [
                "The Share sheet sends at once: no extra screen with Cancel and Send; a small note shows it is on its way.",
                "The main button is now called Send, in deep green (it was blue). The app icon is deep green too.",
                "The Sent list clears after 30 days and shows \"Delivered as ...\" with the name the Mac gave the file.",
                "Pick one picture and it opens in Mark first; several pictures or a video go straight away.",
            ]),
        ]),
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

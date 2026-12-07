import SwiftUI

enum GuideData {
    static let parts: [GuidePart] = [
        GuidePart(title: "Send", symbol: "paperplane.fill", colour: Palette.send, lines: [
            GuideLine("Tap Send, which says where it goes (Mac, iPad or iPhone), then pick Photos and Videos or Files; pick as many as you like."),
            GuideLine("Photos go as the original. Over 100 MB the app asks first."),
            GuideLine("A bar shows how far a big file is; a failure is tried again quietly 3 times."),
        ]),
        GuidePart(title: "iPad", symbol: "ipad", colour: Palette.guide, lines: [
            GuideLine("On a wide iPad screen the main screen has two columns: Send, Last screenshots and Sent on the left, From your Mac on the right."),
            GuideLine("When the window is narrow, it is one list, like on the iPhone."),
            GuideLine("Send, Mark and Share work the same; the name under the icon is Hand Over iPad."),
        ]),
        GuidePart(title: "iPhone and iPad", symbol: "ipad.and.iphone", colour: Palette.send, lines: [
            GuideLine("Above Send, pick To: Mac, or your other device (iPad on the iPhone, iPhone on the iPad)."),
            GuideLine("It arrives in From your iPhone or From your iPad when Hand Over is opened there."),
            GuideLine("The Share sheet in other apps still goes to the Mac."),
        ]),
        GuidePart(title: "Mark", symbol: "pencil.tip.crop.circle", colour: Palette.news, lines: [
            GuideLine("Pick one picture and the Mark screen opens: Arrow, Box, Line, Pen, Text, Number, Crop."),
            GuideLine("Each tool has its own colour; pick another colour or one of 3 thicknesses."),
            GuideLine("Undo, or shake the phone. The bottom button (Send to Mac, iPad or iPhone) sends it in one tap."),
        ]),
        GuidePart(title: "Select and change", symbol: "cursorarrow", colour: Palette.guide, lines: [
            GuideLine("Select (first tool): tap any mark; drag to move, drag its handles to change it."),
            GuideLine("A colour or thickness now changes the selected mark; Duplicate copies it, Delete removes it."),
            GuideLine("Box: Fill, Rounded. Line: Dashed, ends. Text: Box, Bold, size S M L. Undo and Redo at the top."),
        ]),
        GuidePart(title: "More: style, beautify, Anna", symbol: "ellipsis.circle", colour: Palette.folder, lines: [
            GuideLine("More (top) holds Style: save your colours and options under a name, and put them back."),
            GuideLine("Beautify puts the picture on a calm background with rounded corners and a shadow."),
            GuideLine("Send to Anna opens Messages with the picture; set her in Settings, Marking."),
        ]),
        GuidePart(title: "Recent marks", symbol: "clock.arrow.circlepath", colour: Palette.news, lines: [
            GuideLine("Recent marks (under the screenshots) keeps your last 20 marked pictures."),
            GuideLine("Tap one: it opens with its marks still editable."),
            GuideLine("Send it again to the Mac, or to Anna."),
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
            GuideLine("One picture: blue Mark marks it first, green Send sends it as it is."),
            GuideLine("Text and web links land on the Mac clipboard; the Share sheet always sends to the Mac."),
        ]),
        GuidePart(title: "Mac reachable?", symbol: "desktopcomputer", colour: Palette.delivered, lines: [
            GuideLine("The Mac tells the phone every minute that it is there; an iPad or iPhone counts as seen while Hand Over is open on it."),
            GuideLine("Green tick: \"Mac last seen 2 min ago\" (or \"iPad last seen 2 h ago\"). Orange clock: that device is away."),
            GuideLine("If it is away, files wait safely in iCloud until it is back or opened."),
        ]),
        GuidePart(title: "Sent list", symbol: "clock", colour: Palette.waiting, lines: [
            GuideLine("Every file you send shows in the Sent list for 30 days."),
            GuideLine("Waiting: it is on its way and the other device has not taken it yet."),
            GuideLine("Delivered: the other device has it, and the list says what it is called there."),
            GuideLine("Each item says From iPhone or iPad, To Mac, iPad or iPhone, with small symbols."),
        ]),
        GuidePart(title: "From your Mac", symbol: "arrow.down.doc", colour: Palette.folder, lines: [
            GuideLine("Drop a file on the Mac's menu bar icon and it shows here, with a small picture of itself."),
            GuideLine("Something new from the Mac shows in green with the word New, and the heading turns green."),
            GuideLine("The green goes away when you leave the app after seeing it."),
            GuideLine("Tap it to open it, or use the share button."),
            GuideLine("A file from the Mac reaches both your iPhone and your iPad."),
            GuideLine("Swipe left to remove it from this iPhone or iPad only."),
        ]),
    ]

    static let signs: [GuideSign] = [
        GuideSign(sample: .symbol("rectangle.dashed", .blue), meaning: "Dashed blue frame with handles: the selected mark."),
        GuideSign(sample: .symbol("circle", .orange), meaning: "Orange round handle in the middle of an arrow: drag it to bend the arrow."),
        GuideSign(sample: .words("Saved to Photos", Palette.delivered), meaning: "Under a file from the Mac: it is already in your Photos."),
        GuideSign(sample: .symbol("clock", Palette.waiting), meaning: "Orange clock in the Sent list: on its way, the Mac has not taken it yet."),
        GuideSign(sample: .symbol("checkmark.circle.fill", Palette.delivered), meaning: "Green tick in the Sent list: the Mac has the file. At the top: the Mac was seen a moment ago."),
        GuideSign(sample: .symbol("clock.badge.exclamationmark", Palette.waiting), meaning: "Orange clock at the top: the Mac has not been seen for a while; files wait in iCloud."),
        GuideSign(sample: .symbol("exclamationmark.triangle.fill", Palette.problem), meaning: "Red triangle: something went wrong; the file was not sent and is still where it was."),
        GuideSign(sample: .words("Mark", Palette.mark), meaning: "Blue button in the Share sheet: mark the picture before it goes to the Mac."),
        GuideSign(sample: .words("Send", Palette.send), meaning: "The big green button: pick what to hand over."),
        GuideSign(sample: .words("Number", Palette.news), meaning: "Mark: tap to place 1, 2, 3 ... Start at changes the first number; Letters A B C uses letters."),
        GuideSign(sample: .words("New", Palette.delivered), meaning: "Small green dot and New beside a file from the Mac, and a green From your Mac heading: it arrived and you have not seen it yet."),
        GuideSign(sample: .symbol("doc", Palette.folder), meaning: "Purple page: a file from your Mac."),
        GuideSign(sample: .words("To  Mac | iPad", Palette.send), meaning: "Above Send: where the next file goes; tap the other part to change it."),
        GuideSign(sample: .symbol("iphone", .secondary), meaning: "Small iPhone or iPad symbol in the Sent list: the device that sent it; the small Mac symbol: where it went."),
    ]

    static let releases: [Release] = [
        Release(version: "0.15", date: "7 December 2026", sections: [
            ("New", [
                "Above the Send button there is now a choice \"To\" with two parts, Mac and iPad on the iPhone, Mac and iPhone on the iPad, each with a small symbol and a word; before, everything went to the Mac only.",
                "Your choice is remembered, so the next time Hand Over opens it still points where you left it.",
                "On the other device a new list appears, \"From your iPhone\" on the iPad or \"From your iPad\" on the iPhone, but only when something has arrived.",
                "It works like From your Mac: a small picture, a green New until you leave the app, tap to open, a share button, and swipe left to Remove from this device only.",
                "Files arrive when Hand Over is opened on the other device, and every 20 seconds while it is open; until then they wait safely in iCloud, and are kept 30 days.",
                "Text and web links sent to an iPhone or iPad arrive as a small file in that list; on the Mac they still go to the clipboard.",
                "Names are kept as they were; if a name is already there, the new file gets \" 2\", \" 3\" and so on.",
            ]),
            ("Changed", [
                "The Send button now says where it goes: \"Send to Mac\", \"Send to iPad\" or \"Send to iPhone\"; before, it always said Send.",
                "The line under it says when that device was last seen, for example \"iPad last seen 2 h ago · files wait in iCloud\"; an iPad or iPhone counts as seen while Hand Over is open on it, and the Mac line works as before.",
                "Photos and Videos, Files, the Last screenshots strip (tap to mark, hold to send as it is) and Recent marks all follow the choice; before, they always went to the Mac.",
                "The button on the Mark screen now says \"Send to iPad\" or \"Send to iPhone\" when that is chosen; before, it said Send to Mac.",
                "The Sent list says \"From iPhone To iPad\" (or the other way) with small symbols; the green tick means the other device has taken it, the orange clock that it is still waiting.",
                "The Share sheet (Hand Over in another app) is unchanged and still sends to the Mac.",
            ]),
        ]),
        Release(version: "0.14", date: "7 December 2026", sections: [
            ("New", [
                "Every item in the Sent list now has a line \"From iPhone To Mac\" or \"From iPad To Mac\", with a small iPhone or iPad symbol and a small Mac symbol in grey. Before, the line did not exist, so there was no way to tell which device had sent an item.",
                "The Sent list is shared by your iPhone and your iPad through iCloud, as it always was; now you see which of the two sent each item.",
                "Items sent before this version show \"From iPhone\". Before, the iPad did not exist in the app, so they can only have come from the iPhone.",
            ]),
        ]),
        Release(version: "0.13", date: "7 December 2026", sections: [
            ("Changed", [
                "Share sheet, one picture: the Mark button is now blue and full colour. Before, it was a pale pink-red outline, which looked like a warning.",
                "The two buttons now stand one above the other, Mark on top and Send below. Before, they stood side by side with Mark on the left.",
                "Both buttons have bigger words and bigger symbols. The picture symbol above them is about three times as big (110 points, before 34) and blue.",
            ]),
        ]),
        Release(version: "0.12", date: "7 December 2026", sections: [
            ("New", [
                "Hand Over now runs on iPad, iPad mini too, as a real iPad app: full screen, every way of holding it, and side by side with other apps. Before, it was iPhone only and opened as a small iPhone window.",
                "On a wide iPad screen the main screen has two columns: Send, Mac last seen, Last screenshots and Sent on the left, From your Mac on the right. Before, there was one list.",
                "The Share sheet and the Mark screen work on iPad; the Mark screen has a bigger picture and Apple Pencil draws like a finger. Before, neither existed on iPad.",
                "Files from the Mac now reach both your iPhone and your iPad. Before, the first device that opened Hand Over took the file and cleared it from iCloud, so the other one never got it.",
            ]),
            ("Changed", [
                "On a narrow window (iPad mini upright, or side by side) the main screen is one list, like on the iPhone.",
                "The Last screenshots strip shows each screenshot in its own shape, so wider iPad screenshots are no longer squeezed. Before, all had the same shape.",
                "The name under the icon on iPad is Hand Over iPad; on iPhone it is still Hand Over iPhone.",
                "Each device now takes its own copy of a file from the Mac and leaves a small note in iCloud; the file is cleared once every device opened in the last 30 days has it, and files older than 30 days are cleared anyway. Before, the first device cleared it.",
                "Swiping left to Remove a file from the Mac removes it on that device only. Before, there was only one device to remove it from.",
            ]),
        ]),
        Release(version: "0.11", date: "7 December 2026", sections: [
            ("New", [
                "Things from your Mac now show in green with the word New until you have seen them, and the From your Mac heading turns green too. Before, they looked like every other item.",
                "You have seen them once you leave the app with them listed. Things that arrive while the app is open stay green until you leave.",
            ]),
        ]),
        Release(version: "0.10", date: "7 December 2026", sections: [
            ("Changed", [
                "Nothing new on the iPhone. The version number follows the Mac app, which now shows a small green dot when something has arrived.",
            ]),
        ]),
        Release(version: "0.9", date: "7 December 2026", sections: [
            ("New icon", [
                "The app icon now shows a pen in the tray. Before, it showed an arrow going down into the tray. Nothing else changed.",
            ]),
        ]),
        Release(version: "0.8", date: "7 December 2026", sections: [
            ("New: pictures in From your Mac", [
                "Each file in the From your Mac list now shows a small picture of itself (a screenshot, a PDF, a document) next to its name. Before, every file had the same plain symbol. A file with no picture, or one still loading, keeps the symbol.",
            ]),
        ]),
        Release(version: "0.7", date: "7 December 2026", sections: [
            ("Name", [
                "The app is now called Hand Over iPhone under its icon, so it is not mixed up with AMS Hand Over Mac on the Mac. Nothing else changed.",
            ]),
        ]),
        Release(version: "0.6", date: "6 December 2026", sections: [
            ("New: the iPhone marks like the Mac", [
                "Select tool: tap any mark, drag it to move it, drag its handles to change it (box corners, line and arrow ends, text and number size). Before, only arrows could be changed after drawing.",
                "A colour or thickness now changes the selected mark (arrows too). Duplicate copies the selected mark; Delete removes it.",
                "Options like on the Mac: Box with see-through Fill and Rounded corners; Line Dashed with Plain, Dot or Bar ends; Text with a coloured Box, Bold, and size S, M, L.",
                "Redo next to Undo.",
                "More (top right of the Mark screen): Style saves your colours and options under a name and puts them back with one tap; Beautify puts the picture on a calm background with rounded corners and a soft shadow; Send to Anna opens Messages with the picture.",
                "Recent marks: the last 20 marked pictures, under Last screenshots; they open with their marks still editable.",
                "Settings has a new page, Marking: the Beautify background and the Quick send person, with Cancel and Save.",
            ]),
        ]),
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

import SwiftUI

enum GuideData {
    static let parts: [GuidePart] = [
        GuidePart(title: "Send", symbol: "paperplane.fill", colour: Palette.send, lines: [
            GuideLine("Tap Send, which says where it goes (Mac, iPad or iPhone), then pick Photos and Videos or Files; pick as many as you like."),
            GuideLine("Photos go as the original. Over 100 MB the app asks first."),
            GuideLine("A bar shows how far a big file is; a failure is tried again quietly 3 times."),
            GuideLine("If it still fails, a red line with Try again stays until it is sent or you tap Dismiss."),
        ]),
        GuidePart(title: "iPad", symbol: "ipad", colour: Palette.guide, lines: [
            GuideLine("On a wide iPad screen the main screen has two columns: Send, Last screenshots and Sent on the left, From your Mac on the right."),
            GuideLine("When the window is narrow, it is one list, like on the iPhone."),
            GuideLine("Send, Mark and Share work the same; the name under the icon is Hand Over iPad."),
        ]),
        GuidePart(title: "iPhone and iPad", symbol: "ipad.and.iphone", colour: Palette.send, lines: [
            GuideLine("Above Send, pick To: Mac, or your other device (iPad on the iPhone, iPhone on the iPad)."),
            GuideLine("It arrives in From your iPhone or From your iPad when Hand Over is opened there."),
            GuideLine("The Share sheet has the same To switch; with no screen it uses your last choice."),
        ]),
        GuidePart(title: "Mark", symbol: "pencil.tip.crop.circle", colour: Palette.news, lines: [
            GuideLine("Pick one picture and the Mark screen opens: Arrow, Box, Line, Pen, Text, Number, Crop, Hide."),
            GuideLine("Each tool has its own colour; pick another colour or one of 3 thicknesses."),
            GuideLine("Undo, or shake the phone. The bottom button (Send to Mac, iPad or iPhone) sends it in one tap."),
            GuideLine("With a keyboard on the iPad, V A R L P T N C B pick the tools and \u{2318}Return sends; small grey letters show the keys."),
        ]),
        GuidePart(title: "Hide what is private", symbol: "eye.slash", colour: Palette.brown, lines: [
            GuideLine("Hide (brown, last tool): drag over a name, a number or a face."),
            GuideLine("It becomes solid blocks that cannot be read, in the preview and in the sent picture."),
            GuideLine("Select moves it, drags its corners, duplicates or removes it; the Share sheet preview may show the blocks in a different size."),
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
            GuideLine("A picture opens straight in Mark; mark it, or leave it as it is."),
            GuideLine("Top right, two green buttons: the iPad sends it to the iPad, the Mac sends it to the Mac."),
            GuideLine("Several pictures (2 to 10): one by one, each with its own iPad or Mac button; Skip leaves one out."),
            GuideLine("Cancel closes the Share sheet; nothing is sent."),
            GuideLine("Text and web links sent to the Mac land on its clipboard."),
            GuideLine("After Send, it says \u{201C}Putting it into iCloud\u{2026}\u{201D} and waits until iCloud has the file (20 seconds at most)."),
            GuideLine("Green tick \u{201C}Handed over to Mac\u{201D}: it is in iCloud now; the Mac takes it within seconds when it is awake."),
            GuideLine("If iCloud is slow, the note says so: the file is safe on this iPhone, goes on its own, and shows as Waiting until the Mac has it."),
            GuideLine("The Share sheet itself can take a few seconds to open; that is the iPhone starting it."),
        ]),
        GuidePart(title: "Tell me when something arrives", symbol: "bell.badge", colour: Palette.folder, lines: [
            GuideLine("Settings has a switch \u{201C}Tell me when something arrives\u{201D} (on)."),
            GuideLine("The iPhone looks now and then, often within the hour; a notice says \u{201C}From your Mac: Report.pdf\u{201D}. Open Hand Over to get things at once."),
            GuideLine("If notifications are off for Hand Over in the iPhone\u{2019}s Settings, an amber line says so and opens them."),
        ]),
        GuidePart(title: "Mac reachable?", symbol: "desktopcomputer", colour: Palette.delivered, lines: [
            GuideLine("The Mac tells the phone every minute that it is there; an iPad or iPhone counts as seen while Hand Over is open on it."),
            GuideLine("Green tick: \"Mac last seen 2 min ago\" (or \"iPad last seen 2 h ago\"). Orange clock: that device is away."),
            GuideLine("If it is away, files wait safely in iCloud until it is back or opened."),
        ]),
        GuidePart(title: "Sent list", symbol: "clock", colour: Palette.waiting, lines: [
            GuideLine("Every file you send shows in the Sent list for 30 days, with a small picture or symbol first."),
            GuideLine("Waiting (clock): on its way. Delivered (green tick): the other device has it, and the list says what it is called there."),
            GuideLine("Each item says From iPhone or iPad, To Mac, iPad or iPhone, with small symbols."),
            GuideLine("Send again sends it once more to where it first went, for 7 days after it was sent."),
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
        GuideSign(sample: .symbol("checkmark.circle.fill", Palette.delivered), meaning: "Green tick in the Sent list: the Mac has the file. At the top: the Mac was seen a moment ago. In the Share sheet: \u{201C}Handed over to Mac\u{201D}, the file is in iCloud."),
        GuideSign(sample: .symbol("clock.badge.exclamationmark", Palette.waiting), meaning: "Orange clock at the top: the Mac has not been seen for a while; files wait in iCloud."),
        GuideSign(sample: .symbol("exclamationmark.triangle.fill", Palette.problem), meaning: "Red triangle: something went wrong; the file was not sent and is still where it was."),
        GuideSign(sample: .symbol("ipad", Palette.send), meaning: "Green iPad button on the Share sheet\u{2019}s Mark screen: send this picture to the iPad (on the iPad: an iPhone)."),
        GuideSign(sample: .symbol("desktopcomputer", Palette.send), meaning: "Green Mac button on the Share sheet\u{2019}s Mark screen: send this picture to the Mac."),
        GuideSign(sample: .words("Send", Palette.send), meaning: "The big green button: pick what to hand over."),
        GuideSign(sample: .words("Number", Palette.news), meaning: "Mark: tap to place 1, 2, 3 ... Start at changes the first number; Letters A B C uses letters."),
        GuideSign(sample: .words("New", Palette.delivered), meaning: "Small green dot and New beside a file from the Mac, and a green From your Mac heading: it arrived and you have not seen it yet."),
        GuideSign(sample: .symbol("doc", Palette.folder), meaning: "Purple page: a file from your Mac."),
        GuideSign(sample: .words("To  Mac | iPad", Palette.send), meaning: "Above Send: where the next file goes; tap the other part to change it."),
        GuideSign(sample: .symbol("iphone", .secondary), meaning: "Small iPhone or iPad symbol in the Sent list: the device that sent it; the small Mac symbol: where it went."),
        GuideSign(sample: .symbol("eye.slash", Palette.brown), meaning: "Brown Hide tool in Mark: drag over what should not be readable; it becomes blocks."),
        GuideSign(sample: .symbol("arrow.clockwise", Palette.send), meaning: "Green Send again in the Sent list, and Try again in the red Problem box: send it once more."),
        GuideSign(sample: .symbol("keyboard", .secondary), meaning: "Small grey letter on a tool button (iPad with a keyboard): the key that picks that tool."),
        GuideSign(sample: .symbol("exclamationmark.triangle.fill", Palette.waiting), meaning: "Amber triangle in Settings: notifications are off for Hand Over, so nothing tells you when something arrives; tap to open the iPhone\u{2019}s Settings."),
    ]

    static let releases: [Release] = [
        Release(version: "0.37", date: "15 December 2026", sections: [
            ("Changed", [
                "Share sheet with pictures: the picture now opens straight in the Mark screen. Before, a screen came first where you picked To: Mac or iPad, then Mark or Send.",
                "On the Mark screen from the Share sheet, the green \u{201C}Send to Mac\u{201D} button at the top right is now two small green buttons with no words: an iPad and a Mac (on the iPad: an iPhone and a Mac). A tap sends the picture there through iCloud, into that device\u{2019}s folder. Not marked = sent as it is.",
                "Several pictures (2 to 10): each one opens in turn with the same two buttons, so each can go to a different place; Skip leaves one out. The last note names every place, for example \u{201C}Handed over to iPad and Mac\u{201D}. Before, all of them went to the one place picked first, and \u{201C}Send all\u{201D} sent them without marking.",
                "Cancel on that Mark screen now closes the Share sheet. Before, it went back to the To screen, which is gone.",
                "Shares that are not pictures (text, links, other files) still go at once to the last place you picked.",
                "A quick double tap on the iPad or Mac button sends the picture only once; the buttons switch off after the first tap.",
                "If the iPhone is slow to show the Share sheet (over 5 seconds), the old screen with To, Mark and Send appears instead, so you are never stuck.",
                "The line under the green tick fits several places: \u{201C}the iPad and the Mac take it within seconds\u{201D}.",
            ]),
            ("New", [
                "Text in Mark has two smaller sizes: XXS and XS, before S, M and L. XS is about half of M, XXS about a third. Before, S was the smallest. Saved styles and older marks keep their size.",
            ]),
            ("Guide", [
                "How it works: the part Share sheet describes the new way; Signs in this app has the green iPad and Mac buttons; the old To switch sign of the Share sheet is gone.",
            ]),
        ]),
        Release(version: "0.28", date: "10 December 2026", sections: [
            ("Fixed", [
                "Marking remembers your options. Rounded and Fill for the box, Dashed and the ends for the line, Box, Bold and size for text stay as you last set them, also after closing the app. Before: every new picture started with square corners and the other options off again.",
                "The Share sheet remembers its own choice the first time you set it there.",
            ]),
        ]),
        Release(version: "0.22", date: "8 December 2026", sections: [
            ("New", [
                "Share sheet, \u{201C}Putting it into iCloud\u{2026}\u{201D}: after Send the screen now says so and waits until iCloud really has the file, at most 20 seconds. Then the green tick \u{201C}Handed over to Mac\u{201D} appears with the line \u{201C}It is in iCloud now; the Mac takes it within seconds when it is awake.\u{201D} Before, the tick came at once, before the file had left the iPhone.",
                "If iCloud takes longer than 20 seconds, the note says: \u{201C}iCloud is slow just now. It is safe on this iPhone and goes on its own; it shows as Waiting in the app until the Mac has it.\u{201D}",
            ]),
            ("Changed", [
                "The green tick screen in the Share sheet now stays 2 seconds; before it stayed 0.9 seconds, too short to read.",
                "The file is now first copied and checked in a private place outside the iCloud folder, then moved into the iCloud folder in one step, so iCloud never sees a half-written file.",
                "The same careful way is used for the Send button in the main app, for sends between iPhone and iPad, and for receipts and the Sent list.",
                "Good to know: the Share sheet itself can take a few seconds to open after you tap Hand Over; that is the iPhone starting it, not Hand Over.",
                "How it works: the part Share sheet describes the new step and the two tick lines; Signs in this app says the green tick in the Share sheet means the file is in iCloud.",
                "The Mac app is unchanged in this release; it gets the same fix at its next release.",
            ]),
            ("Fixed", [
                "A picture shared to the Mac could wait 30 minutes or more on the iPhone before it reached the Mac (on 8 December two screenshots landed 28 and 39 minutes late). The cause: the iPhone put files into the iCloud folder without telling iCloud, so iCloud only noticed them the next time it looked round. Now every putting in, moving and removing of a file in the iCloud folder tells iCloud at once.",
            ]),
            ("Not tried yet", [
                "Not tried on a real iPhone yet: the new waiting step and the two tick lines, and whether the Mac now gets pictures within seconds.",
            ]),
        ]),
        Release(version: "0.21", date: "8 December 2026", sections: [
            ("New", [
                "Hide: a new tool in Mark, brown, the last in the row, with an eye-with-a-line symbol. Drag over what should not be readable and it becomes solid blocks of the average colour. The blocks are the shorter side of the picture divided by 60, never under 10 pixels. They look the same in the preview and in the sent picture (also with Beautify and Crop); in the small Share sheet preview they may look a different size. Select can move it, drag its four corners, Duplicate and Delete it; Undo and Redo work. It has no colour or thickness. Old marks still open. The Mac has the same tool.",
                "Keyboard on the iPad (or an iPhone with a keyboard): V A R L P T N C B pick the tools, \u{2318}Z undoes, \u{21E7}\u{2318}Z redoes, \u{2318}Return sends, Esc lets go of the selected mark or goes back to Select, Delete removes the mark. A small grey letter shows on each tool button while a keyboard is connected. They are off while a text box or the Messages sheet is open. Before, there were no keys in Mark.",
                "Share sheet, the \u{201C}To\u{201D} switch: the offer screen has the same two-part switch as the main screen, Mac and iPad on the iPhone, Mac and iPhone on the iPad, above the buttons. The Send button says \u{201C}Send to Mac\u{201D}, \u{201C}Send to iPad\u{201D} or \u{201C}Send to iPhone\u{201D}, and so does Send on the Mark screen. The note says \u{201C}Sending to iPad\u{2026}\u{201D}, then \u{201C}Handed over to iPad\u{201D}, and a line tells that it shows as Waiting in the app until the iPad has it. A share with no screen (text, a link, several files) uses your last choice. The Sent list says \u{201C}To iPad\u{201D}. Before, the Share sheet always sent to the Mac.",
                "Several pictures in the Share sheet: with 2 to 10 pictures the title is \u{201C}Send these 3 pictures\u{201D} with two buttons, a blue \u{201C}Mark each one\u{201D} and a green \u{201C}Send all\u{201D}. Marking goes one by one: a thin bar above shows \u{201C}Picture 1 of 3\u{201D} in blue, with Skip on the right. Send sends that picture in the background and opens the next; Skip leaves it unsent; Cancel stops (if nothing was sent yet you go back to the offer screen). The last note says \u{201C}Handed over 2 of 3 to Mac\u{201D}; if every picture was skipped the sheet closes. Before, several pictures went at once with no choice.",
                "Sent list, small pictures: each row starts with a small 44 by 44 picture of what you sent (tap for a big look), or a symbol for a photo, text, link or file. The green tick or orange clock now sits in the status line under the name.",
                "Send again: a green button under a sent item sends it once more to where it first went. It shows only while the app still has a copy, kept 7 days (up to 100 MB; the iPhone may remove it sooner), and only for what this device sent.",
                "Try again: in the red Problem box each line now reads \u{201C}name: reason\u{201D} with a \u{201C}Try again\u{201D} button beside it. The file is kept until it is sent or you tap Dismiss. Before, a failed file had no button to try again.",
                "Tell me when something arrives: Settings has a new first section with a switch (on). The iPhone looks for new things in the background at least 15 minutes apart, often within the hour, sometimes later, and sends one notice, for example \u{201C}From your Mac: Report.pdf\u{201D}, \u{201C}From your Mac: 2 new things\u{201D} or \u{201C}From your Mac and iPad: 3 new things\u{201D}, with \u{201C}Open Hand Over to get it.\u{201D}. The same thing never gets a second notice. Hand Over asks for permission the first time you open it after the update. If notifications are off for Hand Over in the iPhone\u{2019}s Settings, an amber line says so, with a button that opens them. Before, nothing told you.",
            ]),
            ("Changed", [
                "Try again works for each problem line on its own, also when two files have the same name.",
                "Send again: the copy is kept 7 days from the moment it was made (and refreshed when you send it again), not from when the file was first created.",
                "The arrival notice comes only once it has really been shown, and a notice that could not be shown is tried again next time; Hand Over also waits with it when the iPhone stops the background look early.",
                "The Share sheet keeps a picture it is still sending in a safe place first, so a large picture is never cut short.",
                "Mark: the tool row now has nine tools and does not scroll sideways: the spacing is 2, the symbols 18 points and the titles shrink to 70 %. It may look tight on a small iPhone.",
                "The Share sheet title for one picture is now \u{201C}Send this picture\u{201D}; before it said \u{201C}Send this picture to your Mac\u{201D}. The buttons are Mark and Send to <where>.",
                "How it works has the new parts \u{201C}Hide what is private\u{201D} and \u{201C}Tell me when something arrives\u{201D}, and the parts Send, iPhone and iPad, Mark, Share sheet and Sent list are updated. Signs in this app has the new marks.",
                "The iPhone and iPad jump from 0.15 to 0.21: 0.16 to 0.20 were for the Mac only. The Mac app is 0.21 (23) too.",
                "Not tried on a real iPhone yet: the notices in the background, the Share sheet with several pictures, and the Hide blocks next to a Share sheet preview.",
            ]),
        ]),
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

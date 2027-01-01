import SwiftUI

enum GuideData {
    static let parts: [GuidePart] = [
        GuidePart(title: "Send", symbol: "paperplane.fill", colour: Palette.send, picture: "guide-send",
                  marks: [GuideMark(1, 0.035, 0.486), GuideMark(2, 0.113, 0.711), GuideMark(3, 0.035, 0.924)], lines: [
            GuideLine(1, "To: pick where it goes, the Mac or your other device (iPad on the iPhone, iPhone on the iPad)."),
            GuideLine(2, "Tap Send, then Photos and Videos or Files; pick as many as you like."),
            GuideLine(3, "When that device was last seen: a green tick if just now, an orange clock if it is away."),
            GuideLine("Photos go as the original; over 100 MB the app asks first."),
            GuideLine("A failure is tried again 3 times; then a red line with Try again stays until it is sent or dismissed."),
        ]),
        GuidePart(title: "iPhone and iPad", symbol: "ipad.and.iphone", colour: Palette.send, picture: "guide-send",
                  marks: [GuideMark(1, 0.035, 0.486)], lines: [
            GuideLine(1, "Pick iPad (on the iPad: iPhone) to send to your other device instead of the Mac."),
            GuideLine("It arrives under From your iPad or From your iPhone when Hand Over is opened there."),
            GuideLine("A file from the Mac reaches both your iPhone and your iPad."),
        ]),
        GuidePart(title: "iPad", symbol: "ipad", colour: Palette.guide, lines: [
            GuideLine("On a wide iPad screen the main screen has two columns: sending on the left, From your Mac on the right."),
            GuideLine("When the window is narrow, it is one list, like on the iPhone."),
            GuideLine("Send, Mark and Share work the same; the name under the icon is Hand Over iPad."),
        ]),
        GuidePart(title: "Last screenshots", symbol: "photo.on.rectangle", colour: Palette.news, picture: "guide-shots",
                  marks: [GuideMark(1, 0.035, 0.41), GuideMark(2, 0.035, 0.949)], lines: [
            GuideLine(1, "Your 5 newest screenshots."),
            GuideLine(2, "Tap one to mark it and send it; press and hold to send it as it is."),
        ]),
        GuidePart(title: "Recent marks", symbol: "clock.arrow.circlepath", colour: Palette.news, picture: "guide-shots",
                  marks: [GuideMark(1, 0.035, 0.77)], lines: [
            GuideLine(1, "Recent marks keeps your last 20 marked pictures."),
            GuideLine("Tap one: it opens with its marks still editable."),
            GuideLine("Send it again to the Mac, or to Anna."),
        ]),
        GuidePart(title: "Mark", symbol: "pencil.tip.crop.circle", colour: Palette.news, picture: "guide-mark",
                  marks: [GuideMark(1, 0.018, 0.958), GuideMark(2, 0.78, 0.07), GuideMark(3, 0.29, 0.07)], lines: [
            GuideLine(1, "The tools: Select, Arrow, Box, Line, Pen, Text, Number, Crop and Hide, each in its own colour; Number is picked when it opens."),
            GuideLine(2, "The green button sends the marked picture to the Mac, iPad or iPhone in one tap."),
            GuideLine(3, "Undo and Redo; shaking the phone undoes too."),
            GuideLine("Above the tools: the colours and 3 thicknesses for the next mark."),
            GuideLine("With a keyboard on the iPad, the small grey letters pick the tools and \u{2318}Return sends."),
        ]),
        GuidePart(title: "Hide what is private", symbol: "eye.slash", colour: Palette.brown, picture: "guide-mark",
                  marks: [GuideMark(1, 0.64, 0.275), GuideMark(2, 0.905, 0.955)], lines: [
            GuideLine(1, "A hidden name: solid blocks that cannot be read, also in the sent picture."),
            GuideLine(2, "Hide (brown, last tool): drag over a name, a number or a face."),
            GuideLine("Select moves it, drags its corners, duplicates or removes it."),
        ]),
        GuidePart(title: "Select and change", symbol: "cursorarrow", colour: Palette.guide, picture: "guide-mark",
                  marks: [GuideMark(1, 0.115, 0.955), GuideMark(2, 0.824, 0.366), GuideMark(3, 0.03, 0.865)], lines: [
            GuideLine(1, "Select (first tool): tap any mark."),
            GuideLine(2, "The selected mark has a dashed blue frame; drag to move it, drag its handles to change it."),
            GuideLine(3, "Duplicate copies it, Delete removes it; a colour or thickness changes it."),
            GuideLine("Box: Fill, Rounded. Line: Dashed, ends. Text: Box, Bold, sizes XXS to L."),
        ]),
        GuidePart(title: "Curved arrow, zoom", symbol: "arrow.up.right", colour: Palette.send, picture: "guide-mark",
                  marks: [GuideMark(1, 0.67, 0.45), GuideMark(2, 0.69, 0.84)], lines: [
            GuideLine(1, "Every arrow is curved: drag the orange middle handle to bend it."),
            GuideLine(2, "Straighten makes the selected arrow straight again."),
            GuideLine("Pinch to zoom, two fingers to move; Fit shows the whole picture."),
        ]),
        GuidePart(title: "More: style, beautify, Anna", symbol: "ellipsis.circle", colour: Palette.folder, lines: [
            GuideLine("More (top of the Mark screen) holds Style: save your colours and options under a name, and put them back."),
            GuideLine("Beautify puts the picture on a calm background with rounded corners and a shadow."),
            GuideLine("Send to Anna opens Messages with the picture; set her in Settings, Marking."),
        ]),
        GuidePart(title: "Share sheet", symbol: "square.and.arrow.up", colour: Palette.folder, lines: [
            GuideLine("In any app, tap Share and choose Hand Over; the iPhone can take a few seconds to open it."),
            GuideLine("A picture opens straight in Mark; mark it, or leave it as it is."),
            GuideLine("Top right, two green buttons: the iPad sends it to the iPad, the Mac to the Mac."),
            GuideLine("Several pictures (2 to 10) come one by one, each with its own buttons; Skip leaves one out."),
            GuideLine("Cancel closes the Share sheet and nothing is sent; text and links go to the Mac\u{2019}s clipboard."),
            GuideLine("A green tick \u{201C}Handed over to Mac\u{201D} means it is in iCloud; the Mac takes it within seconds when awake."),
        ]),
        GuidePart(title: "From your Mac", symbol: "arrow.down.doc", colour: Palette.folder, picture: "guide-frommac",
                  marks: [GuideMark(1, 0.729, 0.295), GuideMark(2, 0.892, 0.52), GuideMark(3, 0.035, 0.795)], lines: [
            GuideLine("Drop a file on the Mac\u{2019}s menu bar symbol and it shows here, with a small picture of itself."),
            GuideLine(1, "Green New and a green heading: it arrived and you have not seen it yet; it goes when you leave the app."),
            GuideLine(2, "Share it; tap the row to open it."),
            GuideLine(3, "Saved to Photos: a picture from the Mac is already in your Photos."),
            GuideLine("Swipe left to remove it from this iPhone or iPad only."),
        ]),
        GuidePart(title: "Sent list", symbol: "clock", colour: Palette.waiting, picture: "guide-sent",
                  marks: [GuideMark(1, 0.035, 0.77), GuideMark(2, 0.69, 0.62)], lines: [
            GuideLine("Everything you send stays here for 30 days, with a small picture or symbol first."),
            GuideLine(1, "Orange clock, Waiting: on its way; a green tick, Delivered: the other device has it."),
            GuideLine(2, "From iPhone or iPad, To Mac, iPad or iPhone, with small symbols."),
            GuideLine("Send again sends it once more to where it first went, for 7 days."),
        ]),
        GuidePart(title: "Mac reachable?", symbol: "desktopcomputer", colour: Palette.delivered, picture: "guide-send",
                  marks: [GuideMark(1, 0.035, 0.924)], lines: [
            GuideLine(1, "Green tick: \u{201C}Mac last seen just now\u{201D}; an orange clock: that device is away."),
            GuideLine("The Mac says every minute that it is there; an iPad or iPhone counts while Hand Over is open on it."),
            GuideLine("If it is away, files wait safely in iCloud until it is back."),
            GuideLine("An orange Wi-Fi mark: this device has no internet, or iCloud has not taken your files yet; keep Hand Over open then."),
        ]),
        GuidePart(title: "Tell me when something arrives", symbol: "bell.badge", colour: Palette.folder, picture: "guide-settings",
                  marks: [GuideMark(1, 0.73, 0.26), GuideMark(2, 0.03, 0.373)], lines: [
            GuideLine(1, "On from the start: a notice such as \u{201C}From your Mac: Report.pdf\u{201D}."),
            GuideLine(2, "The iPhone looks now and then, often within the hour; open Hand Over to get things at once."),
            GuideLine("If notifications are off for Hand Over in the iPhone\u{2019}s Settings, an amber line says so and opens them."),
        ]),
    ]

    static let signs: [GuideSign] = [
        GuideSign(sample: .number(1), meaning: "A numbered circle on a picture in How it works: the line with the same number explains that spot."),
        GuideSign(sample: .symbol("rectangle.dashed", .blue), meaning: "Dashed blue frame with handles: the selected mark."),
        GuideSign(sample: .symbol("circle", .orange), meaning: "Orange round handle in the middle of an arrow: drag it to bend the arrow."),
        GuideSign(sample: .words("Saved to Photos", Palette.delivered), meaning: "Under a file from the Mac: it is already in your Photos."),
        GuideSign(sample: .symbol("clock", Palette.waiting), meaning: "Orange clock in the Sent list: on its way, the Mac has not taken it yet. In the Share sheet: still on this device, because iCloud has not taken it yet."),
        GuideSign(sample: .symbol("checkmark.circle.fill", Palette.delivered), meaning: "Green tick in the Sent list: the Mac has the file. At the top: the Mac was seen a moment ago. In the Share sheet: \u{201C}Handed over to Mac\u{201D}, the file is in iCloud."),
        GuideSign(sample: .symbol("clock.badge.exclamationmark", Palette.waiting), meaning: "Orange clock at the top: the Mac has not been seen for a while; files wait in iCloud."),
        GuideSign(sample: .symbol("wifi.exclamationmark", Palette.waiting), meaning: "Orange Wi-Fi mark at the top: files still wait on this device, because there is no internet or iCloud has not taken them yet."),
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
        Release(version: "0.58.2", date: "1 January 2027", sections: [
            ("Fixed", [
                "Settings \u{203A} Marking \u{203A} Quick send: the two boxes, the name on the button and the phone number or email, now stand in a clear box, by day and by night, each with its name beside it (Name, Send to). Before, they had no box, and this was missed when the Mac got its boxes in 0.58.1.",
            ]),
        ]),
        Release(version: "0.53", date: "29 December 2026", sections: [
            ("New", [
                "Arrow: keep the finger still at the end of a new arrow for half a second and it becomes straight. A short tick is felt. Lift without waiting and it is curved, as before. A pause on the way does not count: move on and the arrow curves again.",
            ]),
            ("Changed", [
                "Note is now a sheet of paper with lines at the far right of the tools row, after a thin line, without a word. Before, it was a button with the word Note above the tools. With a note, the paper is full and has a soft plum ground.",
                "All grey help lines on the Mark screen are gone: the line above the tools, the line under the box where words are typed, and the line under the note box.",
                "Box: Outline and Filled, Square and Rounded are small drawn boxes in place of the words. The one in use has the tool\u{2019}s colour. The controls are 32 points high as before and narrower (90 points in place of about 130).",
                "Line: Solid and Dashed, and Plain, Dot and Bar are small drawn lines in place of the words, the same height as before.",
                "Number: \u{201C}Starts at\u{201D} has no up and down arrows any more.",
            ]),
        ]),
        Release(version: "0.52", date: "29 December 2026", sections: [
            ("New", [
                "A note that travels with the picture but is not on it. On the Mark screen, tap Note (right of the grey line above the tools), type or dictate what the reader should know or do, then Done. Return makes a new line.",
                "When you send, the note is printed in a band under the picture: light paper, dark words, a thin line between. The picture itself is untouched. One paste on the Mac carries the picture and the words, for example into Claude.",
                "Once a picture has a note, the Note button is full colour and the note shows above the tools as it will be printed. Tap either to change it; an empty box takes the note away. Undo and Redo cover the note too.",
                "The words are sized by the picture\u{2019}s width (3.6 %, between 20 and 96 pixels), so they read like the screen\u{2019}s own text. A picture narrower than 480 pixels sits in the middle of a 480 wide page. A note holds up to 2,000 letters and 60 lines; from 1,800 letters on the typing box counts them, and a note that is too long says by how many letters and waits for you to shorten it, so nothing is cut off unseen. A very long note is printed in smaller words, so the band never grows taller than three quarters of the picture\u{2019}s width. Several empty lines in a row become one.",
                "The band comes after Crop and sits inside the Beautify card. A picture with only a note and no marks is sent with its band too. Recent marks keeps the note with the picture.",
                "The note belongs to one picture; the next picture starts without one.",
            ]),
        ]),
        Release(version: "0.51", date: "29 December 2026", sections: [
            ("New", [
                "Every tool now remembers its own colour and its own thickness for the next picture. Before: each new picture began with the standard colours and Medium; only Fill, Rounded, Dashed, the line ends and the text choices were kept.",
                "Text is typed in a box above the keyboard, and the words show on the picture while you type. Return makes a new line, so a text can have several lines. Touch the picture to put the words somewhere else. Before: a small pop-up with one line.",
                "The words of a text can be changed afterwards: with Select, tap a selected text again, or tap the symbol with the letter A and a cursor. A text left empty is removed.",
                "With Select, a text has four round corners: drag one and the text gets smoothly bigger or smaller. Before: one handle that jumped between five sizes. Tapping XXS to L puts it back on a fixed size.",
                "With Select, a box (and a hidden area) has four more handles, one in the middle of each side, to move one side only.",
                "Crop works like in Photos: a frame lies over the picture, with thick corners and a short bar on each side. Drag a corner or a side to make it smaller, drag inside to move it; a grid of thirds shows while you drag. \u{201C}Whole picture\u{201D} takes the crop away. Dragging over the picture when nothing is cut yet still draws a new frame.",
            ]),
            ("Changed", [
                "Box: two switches with words, Outline or Filled and Square or Rounded, so the choice in use is plain to see. Before: two buttons that barely changed when on.",
                "Line: Solid or Dashed is a switch of the same kind as Plain, Dot, Bar. Before: a button with three stripes.",
                "Text: Box and Bold are symbols only, full colour when on and a grey outline when off.",
                "Number: numbers or letters is now two round signs, 1 and A; the one in use is a full circle in the tool\u{2019}s colour. \u{201C}Starts at\u{201D} sits beside it. Before: a row of its own with a switch \u{201C}Letters A B C\u{201D}.",
                "Duplicate and Remove of a selected mark are symbols only (two squares, a bin).",
                "Undo, Redo and More at the top are round buttons with a symbol only.",
                "The Send buttons (Send to Mac, and the iPad and Mac buttons in the Share sheet) are a calm deep green with a thin light edge, the same by day and by night. Before: a brighter flat green.",
                "More: Beautify now says what it does: background, round corners, shadow.",
                "Pen shows no line of explanation any more.",
                "The selected mark has a thin solid blue frame; before, a dashed one.",
            ]),
            ("Fixed", [
                "The words under the tool symbols stand on one line; the Select arrow no longer sits lower than the others.",
            ]),
        ]),
        Release(version: "0.50", date: "27 December 2026", sections: [
            ("Fixed", [
                "The message \u{201C}iCloud is paused: Low Data Mode is on\u{201D} from 0.49 was wrong and is gone: iCloud does move files in that mode. Hand Over now looks at your files themselves instead of guessing.",
                "\u{201C}iCloud is slow: files still wait here\u{201D} appears under Send when iCloud has not taken a file a minute after you sent it. Keep Hand Over open until the line is gone.",
                "Wi-Fi that is connected but has no working internet behind it now shows \u{201C}No internet: files wait here\u{201D}. Before, only a missing connection did.",
                "The Share sheet shows the green tick only when the file really is in iCloud. If not, an orange clock says \u{201C}Waiting to go to Mac\u{201D}. Before, the green tick also came when iCloud was only slow.",
            ]),
            ("New", [
                "When the Mac has not been seen for a while, the line under Send says what that can mean: it may be asleep, off or unable to reach iCloud. The iPhone cannot know which: the Mac\u{2019}s news travels through iCloud too.",
            ]),
            ("Also on the Mac (its 0.50)", [
                "The Mac\u{2019}s menu says it when iCloud is not taking the Mac\u{2019}s files.",
            ]),
        ]),
        Release(version: "0.49", date: "27 December 2026", sections: [
            ("New", [
                "Hand Over now says why files wait. Under the Send button: \u{201C}iCloud is paused: Low Data Mode is on\u{201D} or \u{201C}iCloud is paused: no internet\u{201D}, and what to do. The line goes by itself when the connection is fine. Before: files only showed as Waiting.",
                "The Share sheet then shows an orange clock, \u{201C}Waiting to go to Mac\u{201D} and the reason. Before: a green tick and \u{201C}Handed over to Mac\u{201D}. It looks for at most 8 seconds in Low Data Mode and 3 without internet, before 20, and the note stays 5 seconds, before 2. With an ordinary connection nothing changes.",
                "The reason is this device\u{2019}s own connection; it cannot see the other device\u{2019}s.",
                "Signs in this app has a new sign: the orange Wi-Fi mark.",
            ]),
            ("Also on the Mac (its 0.49)", [
                "The Mac\u{2019}s menu shows the same reason for the Mac.",
            ]),
        ]),
        Release(version: "0.41", date: "17 December 2026", sections: [
            ("Changed", [
                "The Mark screen now opens with Number picked, so your first tap places the number 1. Before: Arrow was picked. Arrow is still one tap away.",
            ]),
            ("Also on the Mac (its 0.41)", [
                "A new picture on the Mac opens with Counter picked too, instead of Arrow.",
            ]),
        ]),
        Release(version: "0.40", date: "15 December 2026", sections: [
            ("Changed", [
                "How it works is now a picture guide. 12 of its 15 parts show a picture of the real screen with invented things: the Send area, Last screenshots, From your Mac, the Sent list, the Mark screen and Settings. Before: 15 grey boxes saying \u{201C}Picture of the screen\u{201D}.",
                "The 3 parts without their own screen (iPad, More, Share sheet) are lines only.",
                "The pictures follow the iPhone\u{2019}s look: a day picture by day, a night picture by night.",
                "Small numbered circles on the pictures point at the spots the lines explain; the line with the same number starts with that circle. 25 circles in all.",
                "The lines are shorter: 55 lines of one sentence each, before 58 longer ones. The Share sheet part has 6 lines, before 10. The full old wording is kept in the app\u{2019}s written description.",
                "Tap a picture, or the \u{201C}Tap to see it bigger\u{201D} label under it, to see the part big with its circles and lines; Done closes it. On the iPad it fills the screen.",
                "Signs in this app has a new sign: the numbered circle (20 signs, before 19).",
            ]),
            ("Also on the Mac (its 0.40)", [
                "How it works on the Mac is a picture guide too: all 5 Hand Over parts have a picture.",
            ]),
        ]),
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

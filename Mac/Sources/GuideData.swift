import SwiftUI

enum GuideData {
    static let parts: [GuidePart] = [
        GuidePart(title: "Receiving", symbol: "tray.and.arrow.down", colour: Palette.send, picture: "guide-mac-settings",
                  marks: [GuideMark(1, 0.588, 0.19), GuideMark(2, 0.62, 0.305), GuideMark(3, 0.36, 0.927)], lines: [
            GuideLine("The app sits in the menu bar and takes each file from iCloud once it has fully arrived."),
            GuideLine(1, "A clear sound tells you something arrived; choose which one, once or twice, or switch it off in Settings, General."),
            GuideLine(2, "An arriving picture goes on the clipboard at once, so you can paste it."),
            GuideLine(3, "A green tick and \u{201C}Watching the inbox\u{201D}: Hand Over is ready to receive."),
            GuideLine("A notice with Mark, Copy and Show in Finder appears; nothing ever opens by itself."),
        ]),
        GuidePart(title: "Day folders", symbol: "folder", colour: Palette.folder, picture: "guide-mac-settings",
                  marks: [GuideMark(1, 0.724, 0.63)], lines: [
            GuideLine("Files go into Downloads, Hand Over, one folder per day, such as 2026-12-05."),
            GuideLine("Screenshots get the date and time as their name; other files keep theirs."),
            GuideLine("The same name twice gets \u{201C} 2\u{201D} added, so nothing is ever overwritten."),
            GuideLine(1, "Switch this on to move day folders older than 30 days to the Bin."),
        ]),
        GuidePart(title: "Text and links", symbol: "doc.on.clipboard", colour: Palette.news, picture: "guide-menu-received",
                  marks: [GuideMark(1, 0.026, 0.368), GuideMark(2, 0.794, 0.2)], lines: [
            GuideLine("Text or a link from the iPhone goes straight onto the Mac\u{2019}s clipboard."),
            GuideLine(1, "It shows under Last received; click it to copy it again."),
            GuideLine(2, "For a file, Copy puts the file itself on the clipboard."),
        ]),
        GuidePart(title: "Send to iPhone", symbol: "iphone.and.arrow.forward", colour: Palette.waiting, picture: "guide-menu-send",
                  marks: [GuideMark(1, 0.598, 0.142), GuideMark(2, 0.437, 0.51), GuideMark(3, 0.583, 0.696)], lines: [
            GuideLine(1, "When the iPhone and iPad were last seen: a green tick if just now, a clock if not."),
            GuideLine(2, "Send to iPhone picks files; dropping files on the menu bar symbol does the same."),
            GuideLine(3, "Send clipboard to iPhone sends what you copied last; it is grey when the clipboard is empty."),
            GuideLine("The files wait in iCloud until the iPhone or iPad opens Hand Over."),
            GuideLine("An orange Wi-Fi mark at the top of the menu: this Mac has no internet, or iCloud is not taking its files just now."),
        ]),
        GuidePart(title: "The menu", symbol: "menubar.rectangle", colour: Palette.guide, picture: "guide-menu",
                  marks: [GuideMark(1, 0.026, 0.475), GuideMark(2, 0.794, 0.476), GuideMark(3, 0.026, 0.763), GuideMark(4, 0.26, 0.945)], lines: [
            GuideLine("The top half is Quick Mark: capture keys, timer, scrolling, recording and Recent pictures."),
            GuideLine(1, "Last received: the last five; drag one into a folder or an app, or click it to find it in Finder."),
            GuideLine(2, "Copy puts that file on the clipboard."),
            GuideLine(3, "Grey lines: when the iPhone and iPad were last seen."),
            GuideLine(4, "Settings and Quit AMS Hand Over Mac are at the end."),
            GuideLine("Pictures too big or too small? Settings, General, Pictures in the menu."),
        ]),
    ]

    static let signs: [GuideSign] = [
        GuideSign(sample: .number(1), meaning: "A numbered circle on a picture in How it works: the line with the same number explains that spot."),
        GuideSign(sample: .asset("TrayPen", Palette.send), meaning: "The menu bar sign, a pen in a tray: AMS Hand Over is watching the inbox, and marks pictures."),
        GuideSign(sample: .asset("TrayPen", Palette.delivered), meaning: "Only the tray of the menu bar sign turns green: something has arrived. The pen keeps its colour. It goes back when you open the menu."),
        GuideSign(sample: .symbol("doc.on.clipboard", Palette.news), meaning: "Clipboard in the menu: this text is on your clipboard; click to copy it again."),
        GuideSign(sample: .symbol("iphone.and.arrow.forward", Palette.waiting), meaning: "Send to iPhone: choose files, or drop them on the menu bar icon."),
        GuideSign(sample: .symbol("checkmark.circle.fill", Palette.delivered), meaning: "Green tick in Settings: the folder is ready to receive."),
        GuideSign(sample: .symbol("wifi.exclamationmark", Palette.waiting), meaning: "Orange Wi-Fi mark at the top of the menu: files wait on this Mac, because there is no internet (click it for the network settings) or iCloud is not taking them just now."),
        GuideSign(sample: .symbol("exclamationmark.triangle.fill", Palette.problem), meaning: "Red triangle: the inbox, the outbox or the folder cannot be reached; nothing is lost, it tries again."),
        GuideSign(sample: .symbol("ipad.and.iphone", Palette.waiting), meaning: "iPhone and iPad symbol on the Start page: you do this step on the iPhone or iPad."),
        GuideSign(sample: .symbol("desktopcomputer", Palette.guide), meaning: "Mac symbol on the Start page: you do this step on the Mac."),
        GuideSign(sample: .words("Show in Finder", Palette.folder), meaning: "Button on the notice: opens the received file in Finder."),
        GuideSign(sample: .symbol("clock", Palette.waiting), meaning: "Clock in the menu, beside \u{201C}iPhone last seen\u{201D} or \u{201C}iPad last seen\u{201D}: that device was seen more than two and a half minutes ago. The green tick circle next to it means it was seen within that time. A device never seen has no line."),
        GuideSign(sample: .symbol("exclamationmark.triangle.fill", Palette.waiting), meaning: "Amber triangle on a menu line or in Settings, Keys: a capture key is taken by another app and does nothing until you change it. Amber always means something needs your attention; red means something went wrong."),
        GuideSign(sample: .words("Copied", Palette.delivered), meaning: "Short tick on a new capture: the picture is already on the clipboard; press Esc and paste it with \u{2318}V."),
        GuideSign(sample: .symbol("arrow.up.doc.on.clipboard", Palette.waiting), meaning: "Send clipboard to iPhone in the menu: sends what you copied last. Greyed when the clipboard is empty."),
    ]

    static let releases: [Release] = [
        Release(version: "0.58.3", date: "1 January 2027", sections: [
            ("Changed", [
                "A search in the list of voices (Settings, General, \u{201C}Spoken text\u{201D}). Before: a plain menu with all the voices on your Mac, which can grow longer than the screen. Now: a list with a search field on top, ready to type in; type a few letters of a name, or English, German or Swedish. Automatic stays on top.",
            ]),
        ]),
        Release(version: "0.58.1", date: "31 December 2026", sections: [
            ("Fixed", [
                "Boxes to type in. Before: under Quick Mark, Quick send, the name and the number had no box at all, and at night the boxes for the spoken texts almost disappeared. Now: each stands in a clear box, with its name on the left and an example inside while it is empty.",
            ]),
        ]),
        Release(version: "0.58", date: "30 December 2026", sections: [
            ("New", [
                "A text of its own for each kind of arrival: a picture, a file, and a link or text. Each has its own Listen button. They are in Settings, General, under \u{201C}Spoken text\u{201D}.",
                "Choose the voice, from the English, German and Swedish voices on your Mac. Automatic follows the language you write in, as before.",
                "Choose the speed: Slow, Normal or Fast.",
            ]),
            ("Changed", [
                "The text you had before is now the text for all three, until you change them.",
                "An empty field now says \u{201C}A picture has arrived\u{201D}, \u{201C}A file has arrived\u{201D} or \u{201C}A link or text has arrived\u{201D}. Before: always \u{201C}Something has arrived\u{201D}.",
                "If different things arrive together, you hear the text of each kind once: picture, file, then link or text. Several pictures at once are said once.",
                "The Settings window is taller again, to make room.",
            ]),
        ]),
        Release(version: "0.57", date: "30 December 2026", sections: [
            ("New", [
                "Your Mac can say a text of your own when something arrives, in place of a sound. In Settings, General, under \u{201C}Sound when something arrives\u{201D}, click \u{201C}Spoken text\u{201D} and write what it should say, up to 100 letters.",
                "Listen says it at once, so you can try it before you save. Once and Twice work for the text too.",
                "Write in English, German or Swedish: the voice follows the language. One or two words alone may be read in your Mac\u{2019}s own voice. If the field is empty, it says \u{201C}Something has arrived\u{201D}.",
            ]),
            ("Changed", [
                "The Settings window is a little taller, to make room for the text.",
            ]),
        ]),
        Release(version: "0.56", date: "30 December 2026", sections: [
            ("Changed", [
                "Settings, General, \u{201C}Received files go to\u{201D} shows the folder in short words, such as \u{201C}Downloads \u{203A} Hand Over\u{201D}. Before: a long path with its middle left out, and no way to see the rest.",
            ]),
            ("New", [
                "Click the folder\u{2019}s name to open it in Finder. If it cannot be opened, a message says so and shows where it should be.",
                "Rest the mouse on the name to see the full path.",
            ]),
        ]),
        Release(version: "0.55", date: "30 December 2026", sections: [
            ("New", [
                "Choose the sound you hear when something arrives: Hero, Glass, Submarine or Funk. The buttons are in Settings, General, under \u{201C}Sound when something arrives\u{201D}. Before: always Hero.",
                "Choose Once or Twice. Before: always twice.",
                "Every click plays the sound as it will be, so you can compare them. Save keeps your choice; Cancel leaves it as it was.",
                "Until you choose, it stays Hero, twice, as in 0.54.",
            ]),
        ]),
        Release(version: "0.54", date: "30 December 2026", sections: [
            ("Changed", [
                "You now hear it when something arrives from the iPhone or iPad: a full, clear sound at full strength, played twice, about 2 seconds in all. Before: one faint tick of half a second at a third of its strength.",
                "Files that arrive together ring once. One that arrives more than about 2 seconds later rings again.",
                "The switch in Settings, General is now called \u{201C}Sound when something arrives\u{201D}. Before: \u{201C}Quiet sound when something arrives\u{201D}. If you had switched it off, it stays off.",
                "The sound follows the Mac\u{2019}s own volume: with the Mac muted you hear nothing. The soft sound when you copy a picture stays.",
            ]),
            ("Also on the iPhone and iPad (their 0.51 to 0.53)", [
                "A new Mark screen: each tool remembers its colour and thickness, drawings in place of words, and an arrow held still at its end becomes straight.",
                "A note under the picture: it is printed in a band below it, so one paste on the Mac carries the picture and the words.",
            ]),
        ]),
        Release(version: "0.50", date: "27 December 2026", sections: [
            ("Fixed", [
                "The menu line \u{201C}iCloud is paused: Low Data Mode is on\u{201D} from 0.49 was wrong and is gone: iCloud does move files in that mode.",
                "\u{201C}iCloud is not taking this Mac\u{2019}s files just now\u{201D} appears only when that is measured: Hand Over\u{2019}s small file, sent every minute, was not taken three times in a row.",
                "Wi-Fi that is connected but has no working internet behind it now shows \u{201C}No internet: files wait\u{201D}. Before, only a missing connection did. To know this, Hand Over asks an Apple page for an answer every 5 minutes or so.",
            ]),
            ("Also on the iPhone and iPad (their 0.50)", [
                "The iPhone says when iCloud has not taken a file yet, and what it can mean when the Mac has not been seen for a while.",
            ]),
        ]),
        Release(version: "0.49", date: "27 December 2026", sections: [
            ("New", [
                "Hand Over now says why nothing arrives or leaves. At the top of the menu: \u{201C}iCloud is paused: Low Data Mode is on\u{201D} or \u{201C}iCloud is paused: no internet\u{201D}. Click it to open the Mac\u{2019}s network settings. The line is gone when the connection is fine. Before: the menu said nothing.",
                "Sending to the iPhone while iCloud is paused: the notice says \u{201C}Waiting to go to your iPhone\u{201D} and why; the marking window and the recording panel say it is waiting too. Before: \u{201C}Sent to your iPhone\u{201D}.",
                "The reason is this device\u{2019}s own connection; it cannot see the other device\u{2019}s.",
                "Signs in this app has a new sign: the orange Wi-Fi mark.",
            ]),
            ("Also on the iPhone and iPad (their 0.49)", [
                "The same line under the Send button and in the Share sheet.",
            ]),
        ]),
        Release(version: "0.48.2", date: "24 December 2026", sections: [
            ("Changed", [
                "The icon in the menu bar takes less room: its place is now as wide as the picture (18 points, was 22). The picture itself is the same size. Before: 2 empty points on each side, so the gap to the next icon looked too wide. Dropping files on the icon works as before.",
            ]),
            ("Fixed", [
                "Open at login: only a copy in an Applications folder can put itself on the Mac's list of apps that open at login. Before, a test copy could do it too.",
            ]),
        ]),
        Release(version: "0.48.1", date: "21 December 2026", sections: [
            ("Fixed in Quick Mark", [
                "Text capture: the three translate buttons were cut off (\"Translate to E…\", \"Ger…\", \"Swed…\"). Now they read English, German and Swedish after a small \"Translate:\" caption, and always fit.",
                "Text capture: the English button stayed bright green even when the words were already English. Now the button for the language you are looking at (or the words' own language) is greyed out.",
            ]),
        ]),
        Release(version: "0.48", date: "21 December 2026", sections: [
            ("New in Quick Mark", [
                "Text capture: a third button, Translate to German (greyed out when the words are already German). The box is wider (540 pt, was 380) to fit three buttons.",
                "Text capture: after you press Copy the original instead, the same button becomes Copy the translation again, so you can swap the clipboard back and forth. Before: no way back to the translation.",
                "Settings, Quick Mark, Capture pointer: a small preview of the pointer, with its green sign, redrawn as you move the slider.",
            ]),
        ]),
        Release(version: "0.47", date: "21 December 2026", sections: [
            ("New in Quick Mark", [
                "Settings, Quick Mark page, new \u{201C}Capture pointer\u{201D}: a slider (0.5 to 4 cm, steps of 0.5) sets how far the green sign sits from the cross. Before: fixed at about 2 cm; the start value is still 2 cm.",
                "Settings, Tool defaults: a button puts every tool back to its first colour and size, and its choices (Text, Rectangle, Line, Pen) back to the start.",
                "Text capture: after a translation, a button Copy the original instead puts the original words back on the clipboard (the translation is on it until you press this). Before: the translation replaced the original and there was no way back except capturing again.",
            ]),
        ]),
        Release(version: "0.46", date: "21 December 2026", sections: [
            ("New in Quick Mark", [
                "Settings has a new page, Tool defaults. For every tool you set what it starts with: its colour; the thickness of Arrow, Rectangle, Line and Pen; the circle size of Numbers; the Text choices (size, bold, box, outline, size follows picture); Rectangle fill, rounded corners and fill strength; Line dashed and ends; Pen as Marker and the Marker colour. A new picture opens with them. Before: colours and sizes could only be changed in the marking bar (they were remembered, but there was no one place to see or set them), and Line dashed and ends started plain every time.",
                "Text capture: the box has a button Translate to English (always) and Translate to Swedish beside it. Before: one Translate button that picked English or Swedish for you.",
            ]),
            ("Changed", [
                "The green sign on the capture pointer (text, dashed frame, window) now sits about 2 cm down and to the right of the cross, so it no longer covers what you are aiming at. Before: it was right beside the cross; for Capture window it sat on the pointer itself. Capture window now also shows the thin cross.",
                "Text capture box: the Copy button is gone. The words are already on the clipboard when the box opens, and after a translation. Before: Copy was the main button there. (Copy for a QR code stays.)",
            ]),
        ]),
        Release(version: "0.45", date: "19 December 2026", sections: [
            ("New in Quick Mark", [
                "While capturing, the pointer now shows what you are about to take. Read text: a thin cross with a small green text sign (A and a text cursor). Capture area: the cross with a small green dashed frame. Capture window: a green window sign in the middle. Before: Read text and Capture area both had the same plain cross, and Capture window showed the pointing hand.",
                "The cross stays thin with a white edge, so you still hit the exact spot, on light and dark screens.",
                "Signs in this app explains the three pointers.",
            ]),
            ("Changed", [
                "Esc while typing a text or an Info box now means \u{201C}done\u{201D}: the words stay on the picture, as with \u{2318} Return or clicking elsewhere. Before: Esc threw away everything you had typed. To take a text away, use \u{2318}Z or select it and press Delete.",
            ]),
        ]),
        Release(version: "0.44.3", date: "18 December 2026", sections: [
            ("New in Quick Mark", [
                "Settings, Quick Mark page, \u{201C}Save (\u{2318}S) puts pictures in\u{201D}: a new button Show in Finder, beside Choose\u{2026} and Default, opens the Save folder in the Finder, so you no longer need to remember where your pictures went. If nothing was saved yet, the folder is made first. Before: the row only showed the folder\u{2019}s path.",
            ]),
        ]),
        Release(version: "0.44.2", date: "17 December 2026", sections: [
            ("Fixed", [
                "The label that appears when you rest the pointer on a bar symbol now shows all its words. Long labels (Focus, for example) wrap onto as many lines as they need, up to 380 points wide. Before: the label was only as tall as one line, so its name was cut at the top and its last line at the bottom.",
            ]),
        ]),
        Release(version: "0.44.1", date: "17 December 2026", sections: [
            ("Fixed", [
                "With a text selected, the Text options fit the bar again: Size follows picture and the sizes XXS\u{2013}L hide while a text is selected, because they only set the size of the next text (a selected text is resized with its round handle). Before: the options ran past the bar\u{2019}s right edge and Recent was cut off.",
            ]),
        ]),
        Release(version: "0.44", date: "17 December 2026", sections: [
            ("New in Quick Mark", [
                "Magnifier beside the spot: drag from the spot to where the lens should sit. The lens shows the spot twice as big, and a thin line with a small dot runs from the lens to the spot, so the lens no longer covers what it shows. Before: the lens always sat on top of the spot.",
                "A click, or a drag shorter than about 60 points, still puts the lens on the spot, as wide as the drag (at least 60 points across).",
                "With Select, moving such a lens keeps its spot where it is; drag the round handle at the line\u{2019}s end to pick another spot. A hidden spot stays hidden inside the lens, and anything drawn over the spot shows there too. A cropped copy never shows, in the lens, what the crop cut away.",
            ]),
            ("Fixed", [
                "The Turn arrows in the bar, while you change the words of a text (double-click) now turns the open box at once. Before: it turned only after you finished.",
                "A selected stroke switched between Pen and Marker keeps its own colour, both ways. Before: Marker turned it yellow (the Marker colour) and Pen turned it back to Pen\u{2019}s colour.",
            ]),
        ]),
        Release(version: "0.43", date: "17 December 2026", sections: [
            ("New in Quick Mark", [
                "Focus tool (F, plum): Spotlight \u{2014} drag a frame and the rest of the picture gets darker. Magnifier \u{2014} drag from a spot outward (or click) for a round lens that shows it twice as big.",
                "Pen has Pen or Marker: Marker draws a wide see-through stroke over words, like a highlighter. It keeps its own colour, yellow at first.",
                "Counter has Tick and Cross next to 1 2 3 and A B C: each click puts a green tick or a red cross; the numbers wait.",
                "Hide has Mosaic, Blur and Solid: blocks as before, a soft blur, or a black bar. It works on the selected spot too.",
                "Text has Outline: an edge round the letters (white, or dark round yellow), so words read on any picture without a box.",
                "Text has Recent: the last 8 words you typed. Pick one and it goes into the open text box, or where you click next. Remove all clears the list.",
                "Line-up guides: while you move a mark, its left, middle or right (top, middle or bottom) locks onto another mark\u{2019}s within 4 points, and a thin blue line shows it. Hold \u{2318} to move freely.",
            ]),
            ("Changed", [
                "Text turned with Turn now shows turned while you type, with its dashed edge. Before: it stayed straight until you finished.",
                "Boxes turn in 15\u{00B0} steps too, with the green handle or [ and ] on a selected box. Before: boxes turned freely.",
                "The Text choices (Box, Outline, Bold, Size follows picture, size XXS\u{2013}L) stay as you left them, for the next picture and after a restart. Before: every picture began with M, Bold, no box.",
                "A magnifier over a hidden spot shows it hidden too, never the picture under it.",
                "The marking bar is wider for the new choices: about 1 190 points with grey keys (was 1 080).",
            ]),
            ("Already there", [
                "Option-drag a mark with Select makes a copy and leaves the original where it was (since 0.21).",
            ]),
        ]),
        Release(version: "0.42", date: "17 December 2026", sections: [
            ("Changed", [
                "Text: the typing box is small when you click, about two letters wide, and grows as you type. Before: an empty box as wide as the whole rest of the picture.",
                "Long words still wrap at the picture\u{2019}s right edge, as before.",
                "The marking bar is a little wider (about 1 080 points with grey keys, was 930), so the Text options fit with the new Turn buttons.",
            ]),
            ("New", [
                "Text can turn in 15\u{00B0} steps. The Text options have Turn with a left and a right button and the turn between them (0\u{00B0}, 15\u{00B0}, 30\u{00B0} \u{2026} up to 180\u{00B0}).",
                "With a text selected, the buttons turn that text; with nothing selected, they set the turn for the next text you type. Each new picture starts straight.",
                "Keys: [ turns left, ] turns right, while the Text tool is in use (on a Swedish keyboard: \u{2325}8 and \u{2325}9).",
                "The green turn handle above a selected text now also snaps to 15\u{00B0} steps. Before: it turned freely. Rectangles still turn freely.",
                "While you type, the words stay straight; they turn when you finish (\u{2318}Return or a click outside).",
                "Info boxes stay straight, so their line still meets the box.",
            ]),
        ]),
        Release(version: "0.41", date: "17 December 2026", sections: [
            ("Changed", [
                "A new picture now opens with Counter picked, so the first click places the number 1. Before: Arrow was picked. Arrow is still one click or the key A away.",
                "If you took Counter off the marking bar in Settings, Quick Mark, a new picture opens with Arrow, as before.",
            ]),
            ("Fixed", [
                "How it works, the menu picture by day: it showed an invented file with an empty small picture. Now it shows the same invented note as the night picture, with its small picture.",
            ]),
            ("Also on the iPhone and iPad (their 0.41)", [
                "The Mark screen opens with Number picked too, instead of Arrow.",
            ]),
        ]),
        Release(version: "0.40", date: "15 December 2026", sections: [
            ("Changed", [
                "How it works, Hand Over side, is now a picture guide. Each of its 5 parts shows a picture of the real screen with invented files: the menu, Last received, the Send to iPhone lines and Settings, General. Before: 5 grey boxes saying \u{201C}Picture of the screen\u{201D}.",
                "The pictures follow the Mac\u{2019}s look: a day picture by day, a night picture by night.",
                "Small numbered circles on the pictures point at the spots the lines explain; the line with the same number starts with that circle. 13 circles in all.",
                "The lines are shorter: 22 lines of one sentence each, before 23 longer ones. The full old wording is kept in the app\u{2019}s written description.",
                "Click a picture, or the \u{201C}Click to see it bigger\u{201D} label under it, to see the part big with its circles and lines; Done or Escape closes it.",
                "Quick Mark side: each picture now has the same \u{201C}Click to see it bigger\u{201D} label, and the big view closes with Done (before: Close). Its lines now start with a coloured dot instead of the numbers 1, 2, 3, because those pictures have no numbered circles. The 6 parts that have no picture yet show their lines only (before: an empty grey box).",
                "Signs in this app has a new sign: the numbered circle (14 signs on the Hand Over side, before 13).",
            ]),
            ("Also from the iPhone and iPad (their 0.40)", [
                "How it works on the iPhone and iPad is a picture guide too: 12 of its 15 parts have a picture of the real screen.",
            ]),
        ]),
        Release(version: "0.39", date: "15 December 2026", sections: [
            ("New", [
                "You choose the size of the pictures in the menu: Settings, General, \u{201C}Pictures in the menu\u{201D}, Small or Large. Large is on from the start. Small brings back the short menu from before 0.38 (20 points under Last received). Like everything on that page it applies when you press Save.",
            ]),
            ("Changed", [
                "The pictures under Recent pictures are larger too: up to 48 points on their longer side, before 28. With Small chosen they are 28 as before.",
            ]),
        ]),
        Release(version: "0.38", date: "15 December 2026", sections: [
            ("Changed", [
                "The pictures under Last received in the menu are larger: 48 points across, before 20. You can now see what each screenshot shows without opening it. Each row is 54 points tall, before 26, so the menu is about 140 points longer with five files.",
            ]),
            ("Fixed", [
                "The Copy buttons under Last received now all sit in one line at the right edge of the menu. Before, each one sat a little further right than the one above.",
            ]),
        ]),
        Release(version: "0.37", date: "15 December 2026", sections: [
            ("New", [
                "Text (T) and the Info box (I) have two smaller sizes: XXS (8 points) and XS (11 points). The size choice in the bar now reads XXS, XS, S, M, L; before it was S, M, L and the smallest was S (14 points). M stays 18 and L 28. With \u{201C}Size follows picture\u{201D} on, the small sizes grow and shrink with the picture like the others.",
                "From the iPhone and iPad (their 0.37): sharing a picture to Hand Over opens it straight in Mark, with an iPad button and a Mac button to send it. Nothing changes in how the Mac receives it.",
            ]),
        ]),
        Release(version: "0.36", date: "12 December 2026", sections: [
            ("New", [
                "Timer capture now has 1 second too, next to 3 and 5. Open the menu bar pen, Timer capture, and pick Area in 1 second, 3 seconds or 5 seconds, or Full screen in 1, 3 or 5 seconds. For an area you drag the frame first, then a big number counts down and the picture is taken. Before: only 3 or 5 seconds.",
            ]),
        ]),
        Release(version: "0.35", date: "11 December 2026", sections: [
            ("Changed", [
                "Every tool now remembers the last size you chose, just as it already remembered its colour. Pick Small for numbered circles once, and every new circle stays small, in the next picture too and after the Mac restarts. Arrow, Rectangle, Line, Pen and the others each keep their own thickness. Before: one size for all tools, and it went back to Medium with every new picture.",
            ]),
        ]),
        Release(version: "0.34", date: "11 December 2026", sections: [
            ("Changed", [
                "Numbered circles (Counter, key N) are smaller in all three sizes, about a third: size Small is now 7 (before 10), Medium 9 (before 13), Large 12 (before 18). The number inside shrinks with the circle, so it still fits. Circles you placed before keep their size.",
            ]),
        ]),
        Release(version: "0.33", date: "11 December 2026", sections: [
            ("Changed", [
                "Counter (key N): the size symbol in the marking bar, right of the colour dot, is now an empty circle instead of a line. The circle is small, medium or large, just like the numbered circles you place. Its list shows three circles named Small, Medium and Large (keys 7, 8, 9). Before: a line with Thin, Medium and Thick, which did not say that it sets the circle\u{2019}s size. All other tools keep the line.",
                "A numbered circle you selected also shows its own size there, and choosing another size makes that circle smaller or bigger (radius 10, 13 or 18 points). Before: choosing a size for a selected circle changed nothing you could see.",
            ]),
        ]),
        Release(version: "0.32", date: "11 December 2026", sections: [
            ("Fixed", [
                "A picture of a window (click a window while capturing) could come out taller than the window, with a big white area under it when Beautify was on. The picture is now exactly the window: Quick Mark asks the Mac for the window's own size and cuts away any see-through space left at the edges. Before: up to half the picture could be empty white.",
            ]),
        ]),
        Release(version: "0.31", date: "11 December 2026", sections: [
            ("New", [
                "A small see-through tab sits on the top right edge of the marking bar and says \u{201C}AMS Hand Over app + Quick Mark\u{201D}, in the app's green. It reminds you that Quick Mark is part of AMS Hand Over. Rest the pointer on it for a short explanation. Before: the bar showed no app name.",
            ]),
            ("Changed", [
                "The bar window is 17 points taller because of the tab; the bar itself keeps its size and place.",
            ]),
        ]),
        Release(version: "0.30", date: "11 December 2026", sections: [
            ("New", [
                "Info box, a new tool in the marking bar (key I, speech-bubble symbol, coral): a small see-through box with your words and a thin line that points at the thing it explains, ending in a small dot.",
                "Drag from the thing to where the box should sit, then type; \u{2318}Return or a click outside finishes it. A click instead of a drag puts a box without a line.",
                "The box is a light frosted layer with a tint of its colour and a thin edge, so the picture still shows through and the words stay readable. It starts orange; numbers 1\u{2013}6 or the colour dot change it.",
                "With Select: drag the box to move it (the line follows), drag the dot to point somewhere else, drag the round corner handle to make the words bigger or smaller, double-click to change the words.",
                "Size S, M or L in the bar, like Text. The box comes back editable when you reopen a picture from History.",
                "Settings, Quick Mark page, \u{201C}Tools in the top row\u{201D}: a switch for Info box; its key I works even when it is hidden.",
                "How it works has a new part \u{201C}Info box\u{201D}, and \u{201C}Signs in this app\u{201D} explains the see-through box with its line and dot.",
            ]),
            ("Changed", [
                "The top row has eleven tools now (was ten); the bar is about 35 points wider.",
            ]),
        ]),
        Release(version: "0.29", date: "11 December 2026", sections: [
            ("Changed", [
                "Save (\u{2318}S) now sits at the right end of the marking bar, beside Copy (\u{2318}C) and Close (\u{2318}W), with its grey key. Before: it sat in the left group, between Send to Anna and Drag picture.",
                "Save now always shows, like Copy and Close; its switch in Settings, Quick Mark page is gone. Before: you could hide it.",
                "\u{2318}S now saves into Downloads, in a folder called Quick Mark (made the first time). Before: Pictures, Quick Mark. A folder you chose in Settings stays as it is.",
                "Settings, Quick Mark page, \u{201C}Save (\u{2318}S) puts pictures in\u{201D}: Choose\u{2026} still picks any folder; Default now goes back to Downloads, Quick Mark.",
                "The hint on the Save symbol names the folder it saves into.",
            ]),
        ]),
        Release(version: "0.28.1", date: "10 December 2026", sections: [
            ("Fixed", [
                "A box, arrow or line you draw is now really on the clipboard when you paste. Before: the paste often showed the picture without your new mark, although Hand Over said Copied.",
                "The cause was another app: AMS Text Mate reads marked text after every mouse drag by pressing \u{2318}C and then puts the old clipboard back, so the picture without your mark came back. Hand Over now checks the clipboard half a second after each copy and puts your marked picture back if another picture took its place. Text you copy yourself is left alone.",
            ]),
        ]),
        Release(version: "0.28", date: "10 December 2026", sections: [
            ("New", [
                "Drag a received file straight out of the menu: under Last received, press on a file and drag it into a folder, the desktop or another app (Mail, Messages, a note). The file is copied there. Before: you had to open the folder first and copy it from there.",
                "Each received file shows a small picture and a Copy button. Copy puts the file on the clipboard; paste it into a folder or an app with \u{2318}V.",
            ]),
            ("Changed", [
                "A click on a received file still shows it in Finder, as before.",
            ]),
        ]),
        Release(version: "0.27.4", date: "10 December 2026", sections: [
            ("New", [
                "You choose where \u{2318}S saves. Settings, Quick Mark page, \u{201C}Save (\u{2318}S) puts pictures in\u{201D}: Choose\u{2026} picks any folder, Default goes back to Pictures, Quick Mark. The note on the picture names the folder, for example \u{201C}Saved in Screenshots\u{201D}. Before: always Pictures, Quick Mark.",
            ]),
        ]),
        Release(version: "0.27.3", date: "10 December 2026", sections: [
            ("Changed", [
                "The tool settings box is calmer (fill 4 %, edge 22 %; were 9 % and 45 %) and always fills the rest of the top row, so it no longer grows and shrinks with each tool. Its contents sit at the right end.",
                "Settings: the version number now sits in the bottom left corner under the page list. Before: at the bottom of the General page.",
            ]),
        ]),
        Release(version: "0.27.2", date: "10 December 2026", sections: [
            ("New", [
                "When you click a mark you already drew, a small \u{201C}Selected\u{201D} label in the tool's colour appears next to the tool name: the settings in the box now change that mark. Click an empty spot and the label goes; the settings are for the next mark again.",
            ]),
        ]),
        Release(version: "0.27.1", date: "10 December 2026", sections: [
            ("Changed", [
                "The settings of the chosen tool (its name, colour, thickness and options such as Counter's 1 2 3 / A B C and Next) now sit in their own rounded frame, tinted in that tool's colour. Before: only a thin grey line separated them from the tool buttons.",
            ]),
        ]),
        Release(version: "0.27", date: "10 December 2026", sections: [
            ("New", [
                "See-through fill has a strength you choose. Tick See-through fill and a slider appears (0 % clear to 100 % solid, the number next to it). It sets the next box and changes the selected box too. Before: always 25 %.",
            ]),
            ("Changed", [
                "Rounded corners are now on from the start for new boxes. Before: off every time. Your ticks for Rounded corners and See-through fill, and the fill strength, are now remembered between pictures.",
            ]),
        ]),
        Release(version: "0.26", date: "10 December 2026", sections: [
            ("New", [
                "Rounded corners on a rectangle now have a size you choose. Tick Rounded corners in the bar and a Corner slider appears (2 to 80 points, the number next to it). It sets the next box, and changes the selected box too. Before: one fixed small rounding.",
            ]),
            ("Fixed", [
                "The clipboard still missed your newest mark at times (for example a rectangle). Now: the picture is copied again 0.15 seconds after each finished change (was 0.35), and once more the moment you switch to another app or window, so \u{2318}V there always gets the picture as it looks now. A short Copied tick shows each time it is copied, so you can see it happened.",
                "The copied picture now carries two picture kinds (PNG and TIFF), so more apps paste it.",
            ]),
        ]),
        Release(version: "0.25.2", date: "9 December 2026", sections: [
            ("Fixed", [
                "A line, arrow or any other mark you add is now on the clipboard too. Before: the picture was copied only once, when it opened, so \u{2318}V pasted it without your later marks although it said Copied. Now: with \"Copy each picture at once\" on, the picture is copied again a moment after each change you finish (a mark, a move, a crop, Undo, Redo), quietly, without the tick.",
            ]),
        ]),
        Release(version: "0.25.1", date: "9 December 2026", sections: [
            ("Fixed", [
                "The History window now comes to the front. Before: pressing \u{2303} \u{2325} H (or choosing Open history) from another app could open the window behind that app, so it looked as if nothing happened. Now: the window floats above other windows (like the marking picture) and brings itself forward every time, also when it is already open or was minimised. Not tried by hand yet.",
            ]),
        ]),
        Release(version: "0.25", date: "9 December 2026", sections: [
            ("New", [
                "A key that opens the history: \u{2303} \u{2325} H opens the History window from any app. Before, your captures in Pictures, Hand Over history could only be reached through the menu, Recent pictures (a small list, no search), or through AMS Launch Mate when you typed hist. Now one key does it, without Launch Mate.",
                "It is the 6th key in Settings, Keys, named \u{201C}Open history\u{201D}. Before there were 5 keys. You can change it there like the others, and \u{201C}Back to the standard keys\u{201D} puts it back to \u{2303} \u{2325} H. Press \u{2303} \u{2325} H again while the window is open and it comes to the front.",
                "The menu has a new line, Open history, with the same key shown beside it.",
                "The History window: the title is \u{201C}History\u{201D}; at the top a search field \u{201C}Find by the text in the picture\u{201D}; below it small pictures, 4 in a row, newest first, up to 40, each with its time (for example \u{201C}Today 07:52\u{201D} or \u{201C}Yesterday 16:40\u{201D}). The chosen picture has a coloured outline. A line at the bottom lists the keys.",
                "Search by the words in the pictures: type one or more words and the grid keeps only the pictures that contain all of them as text. Capital letters and accents do not matter, and a word also fits inside a longer word. The reading is done by Apple's text recognition on this Mac, in English, Swedish and German; nothing leaves the Mac. Each picture is read once and remembered in the file shot-text.json in Application Support, AMS Hand Over. While it still reads, and you have typed words, you see \u{201C}Reading the pictures\u{2026} 12 of 40\u{201D}.",
                "Keys in the window: the arrow keys move the choice. Return copies the picture to the clipboard and closes the window; paste it with \u{2318}V. \u{2318}Return opens it in the marking window with its marks still changeable. Space (when the search field is empty) shows the chosen picture big inside the window; Space or Esc goes back. Esc closes the window; if the search has words, the first Esc clears them.",
                "A new link, amshandover://history (with no file name), opens the History window. Before, only amshandover://history/ followed by a file name existed.",
            ]),
            ("Changed", [
                "Not changed: Recent pictures in the menu still shows its list, the history folder still keeps the newest 40, and AMS Launch Mate still shows them when you type hist. The iPhone and iPad stay at 0.22.",
            ]),
            ("Guides", [
                "How it works, Quick Mark: a new part \u{201C}History\u{201D}, and the part \u{201C}Keys\u{201D} now says six keys (before five) and names \u{2303} \u{2325} H. No picture for the new part yet.",
                "Not tried by hand yet: the window, the search and the keys.",
            ]),
        ]),
        Release(version: "0.24", date: "9 December 2026", sections: [
            ("New", [
                "Copied at once: a new switch in Settings, Quick Mark, \u{201C}Copy each picture at once\u{201D}, on from the start. The moment a capture shows (area, window, full screen, repeat last area, timer or scrolling capture) the picture is already on the clipboard, and a short tick \u{201C}Copied\u{201D} shows on it. So: capture, press Esc, paste with \u{2318}V anywhere. Before, the picture reached the clipboard only after you pressed Copy (or Return).",
                "Every capture now goes into Recent pictures (menu bar sign, Recent pictures), also the ones you did not mark. Before, only marked pictures were kept.",
                "A new folder, Pictures, Hand Over history, holds the newest 40 captures as ordinary PNG files, named like \u{201C}Screenshot 2026-12-09 at 07.12.33.png\u{201D}. It is kept in step with Recent pictures: when an older picture goes from there, its file goes from the folder too. AMS Launch Mate shows this folder when you type hist in its bar.",
                "A new link, amshandover://history/ followed by the file name, opens that picture in Hand Over with its marks still changeable. AMS Launch Mate uses it for \u{2318}Return on a history line.",
            ]),
            ("Changed", [
                "Esc keeps your marks: with the new switch on, if you marked or cropped the picture, Esc copies the marked picture before the window closes. Before, Esc closed the window without copying your marks. A picture you did not touch is already on the clipboard, so Esc just closes.",
                "Recent pictures keeps the newest 40. Before, it kept the newest 20.",
                "Switch \u{201C}Copy each picture at once\u{201D} off and everything works as in 0.23: nothing is copied until you press Copy, and Esc closes without copying.",
                "Not changed: text capture and screen recordings do not go into Recent pictures or the history folder. The iPhone and iPad stay at 0.22.",
            ]),
            ("Guides", [
                "Signs in this app: the green \u{201C}Copied\u{201D} tick now also means \u{201C}this picture is already on the clipboard\u{201D} right after a capture.",
            ]),
        ]),
        Release(version: "0.23.1", date: "8 December 2026", sections: [
            ("Fixed", [
                "The colour list and the thickness list in the marking bar showed empty rows (only a tick, or one colour patch). Now each is a plain Mac list: every row shows its colour dot or line, its name (Red, Orange \u{2026} or Thin, Medium, Thick), its number key on the right, and a tick on the one in use.",
                "The colour dot and the thickness line in the bar now have a small arrow beside them, so you can see they open a list.",
            ]),
        ]),
        Release(version: "0.23", date: "8 December 2026", sections: [
            ("Changed", [
                "Shift while drawing an arrow or a line now keeps it straight in 5\u{00B0} steps. Before, Shift jumped in 45\u{00B0} steps (flat, upright or diagonal only). Now you get 72 directions round the circle instead of 8.",
                "A Shift-drawn arrow is always straight (no curve). Dragging an arrow\u{2019}s end with Shift held now also makes it straight and keeps the 5\u{00B0} steps; before, the curve stayed.",
                "The Copy button (\u{2318}C) is no longer green all the time. It looks like the buttons beside it, and turns green with a tick for two seconds right after copying, then goes back. Before, it was always green and kept its tick until the window closed.",
                "Space + drag moves the picture also at normal size: the whole picture window moves on the screen, and the marking bar follows (unless you placed the bar yourself). Before, Space + drag did nothing unless you had zoomed in. Zoomed in, it still moves the view inside the picture. The Pan tool (H) does the same.",
            ]),
        ]),
        Release(version: "0.22.1", date: "8 December 2026", sections: [
            ("Fixed", [
                "The marking bar no longer disappears while you mark. When the picked area was nearly as tall as the screen, the bar had no room below or above it and sat inside the picture; the first click on the picture then lifted the picture over the bar and hid it. Now the bar always stays on top of the picture.",
                "Files you send to the iPhone go into iCloud straight away, the same way the iPhone does since 0.22. Before, iCloud sometimes noticed them only on its next round.",
            ]),
        ]),
        Release(version: "0.21.2", date: "8 December 2026", sections: [
            ("Changed", [
                "The menu bar sign (a pen in a tray) has thinner lines: about 1.4 points instead of 2. It now sits as quietly as the Mac's own signs.",
                "The pen in the menu bar sign is a fifth smaller, so it no longer sticks out above the tray; the sign sits in the middle of the bar.",
                "The green tray on arrival works as before. The app icon is unchanged.",
            ]),
        ]),
        Release(version: "0.21.1", date: "8 December 2026", sections: [
            ("Fixed", [
                "Pop-up menus and lists stay in the picture, as with \u{2318}\u{21E7}4. Before, pressing a capture key brought Hand Over to the front, so the app you were in closed its open pop-up menu or list before you could drag over it. Now the screen is frozen the moment you press the key (area, window and text capture), you drag over that still picture, and the picture is cut from it, so whatever was open is in it, even if it closes meanwhile.",
                "Hand Over no longer comes to the front while you pick an area; the app you were in keeps the keyboard. Esc still cancels and Space still moves the frame.",
                "The timer, scrolling and recording captures still take a fresh picture after you pick the area, as before.",
                "Not tried by hand yet: a real pop-up menu, and Space on a Mac where Hand Over is not in front.",
            ]),
        ]),
        Release(version: "0.21", date: "8 December 2026", sections: [
            ("New", [
                "Hide: a new tool in the marking window, key B, brown, with the eye-with-a-line symbol. Drag over what should not be readable (a name, a number, a face) and it becomes a mosaic of solid blocks. The block size is the shorter side of the picture divided by 60, never under 10 pixels, so it grows with the picture. It has no colour or thickness; the number keys beep there. Select can move it, resize it with its eight handles, duplicate it and remove it, and \u{2318}Z takes it back. Hide is part of everything you make from the picture: Beautify, Copy, Save, Send and Drag, and it shows in Recent pictures. The iPhone and iPad have the same tool.",
                "Pin: a new button in the bottom row, \u{2318}P, in front of Settings. It keeps the finished picture floating above all windows, on every desktop, bottom-right, at most 40 % of the screen; several pins step aside so none hides another. Drag a pin to move it; drag its lower-right corner to make it bigger or smaller (the shape stays); rest the pointer on it for a Close button; right-click for Copy, Close or Close all pins. The marking window stays open and shows a small \u{201C}Pinned\u{201D} note, and the picture is also kept in Recent pictures. A switch for the button is in Settings, Quick Mark, The marking bar.",
                "Change a text: double-click a text mark (with Select or Text) and the same box opens again with the old words. \u{2318}Return or a click outside finishes, Esc leaves it as it was, emptied removes the mark, and one \u{2318}Z takes the whole change back. Before, a text could not be changed after it was placed.",
                "Choose the tools: Settings, Quick Mark, The marking bar has a new part, \u{201C}Tools in the top row\u{201D}, with one switch each for Pan, Zoom, Arrow, Rectangle, Line, Pen, Text, Counter, Crop and Hide (all on). A tool you switch off disappears from the bar but its key still works. Select, Copy and Close always show.",
                "Text capture also reads QR codes: a block \u{201C}QR code\u{201D} shows the full content (you can select it), with Copy and, only for a web link, a full-colour Open link button. If there are words and a QR code, both show, the words first, and the words go on the clipboard. If there is only a QR code, its content goes on the clipboard and the line says \u{201C}QR code copied to the clipboard\u{201D}. Before, only words were read.",
                "After you stop a recording, a small panel \u{201C}Recording saved\u{201D} shows the file name and four buttons: Show in Finder, Send to iPhone, Copy and Close (Esc). A green \u{201C}Sent to iPhone\u{201D} or a red \u{201C}Could not send\u{201D} tells how it went. Before, Finder opened by itself when a recording ended.",
                "Capture keys that another app already uses are shown: in Settings, Keys an amber triangle appears under the key with \u{201C}Another app uses \u{2303} \u{2325} F already. This key does nothing until you change it here or in the other app.\u{201D}, and the menu gets an amber line at the top, \u{201C}A capture key is taken by another app \u{2014} open Keys\u{2026}\u{201D}, which opens the Keys page. It is checked when the app starts and when you change a key or go back to the standard keys. Before, a taken key simply did nothing and nothing said why.",
                "Move the frame: hold Space while you drag over an area or over text and the frame moves instead of growing. The hints say so: \u{201C}Drag over the area to mark. Space moves the frame. Esc cancels.\u{201D}",
                "Put an arriving picture on the clipboard: Settings, General has a new switch (on), under \u{201C}Quiet sound when something arrives\u{201D}. A picture sent from the iPhone or iPad is then also on the clipboard, ready to paste into Notes, Mail or Finder. If text and a picture arrive together, the picture is the one on the clipboard. Before, only text went there.",
                "Move old day folders to the Bin: Settings, General has a new switch, off from the start. When it is on, day folders older than 30 days in your Hand Over folder (only folders named like 2026-12-05) go to the Bin, not deleted for good. It runs when the app starts, every 24 hours and right after you press Save with the switch on. A folder exactly 30 days old stays; 31 days goes.",
                "Send clipboard to iPhone: a new line in the menu, under Send to iPhone\u{2026}. It sends what you last copied: files first, else a picture (named like \u{201C}Screenshot 2026-12-08 14.05.30.png\u{201D}), else text (named \u{201C}Text 2026-12-08 14.05.30.txt\u{201D}). When nothing is copied the line is grey and says \u{201C}(clipboard is empty)\u{201D}.",
                "Last seen in the menu: two grey lines above Send to iPhone\u{2026}, for example \u{201C}iPhone last seen 2 min ago\u{201D} and \u{201C}iPad last seen just now\u{201D}, with a green tick circle when the device was seen within the last 150 seconds and a clock when it was longer ago. A device that has never been seen has no line.",
                "The notice for an arrived picture now shows a small picture and has the buttons Mark (opens it in the marking window), Copy and Show in Finder. Other files have Copy and Show in Finder; text has no button. Before, there was only Show in Finder.",
            ]),
            ("Changed", [
                "The marking bar is a little wider because of the new buttons: 892 points with the grey keys (before 800) and 793 without (before 710). These are worked out by the app now and not counted by hand, so the bar always fits what is switched on.",
                "The hint of Select now reads \u{201C}Click a mark; drag moves it; double-click a text to change it.\u{201D} (before: \u{201C}Click a mark; drag moves it, Delete removes it.\u{201D}), so it still fits the bar.",
                "Recent pictures and the History keep only the version with the Hide blocks already in it, so a hidden name can never come back from there.",
                "The \u{201C}Recording saved\u{201D} panel shows \u{201C}Sending to iPhone\u{2026}\u{201D} while it sends and only then the green or red line with the real result.",
                "Send clipboard to iPhone: a file copied in Finder that cannot be read now gives a clear message instead of sending nothing. The menu line checks only what kind of thing is copied, so opening the menu stays quick.",
                "Old day folders go to the Bin only inside a folder named \u{201C}Hand Over\u{201D}; any other folder you chose is never touched.",
                "Text capture reads the words and the QR codes in two separate passes, so one cannot stop the other.",
                "How it works has the new parts \u{201C}Hide what is private\u{201D} and \u{201C}Pin a picture\u{201D}, and the parts for capture, text, recording, keys and the menu are updated. Signs in this app has the new marks.",
                "The Mac app and the iPhone and iPad are both 0.21 (23) now; 0.16 to 0.20 were for the Mac only.",
                "Not tried by hand yet: pasting an arrived picture, Send clipboard with text, picture and file, the menu lines, the notice buttons and the Bin cleaning of an old folder.",
            ]),
        ]),
        Release(version: "0.20", date: "8 December 2026", sections: [
            ("New", [
                "Number keys: in the marking window, 1 to 6 pick the colour (1 red, 2 orange, 3 yellow, 4 green, 5 blue, 6 black) and 7, 8, 9 pick thin, medium, thick. They change the tool you are using, or the selected mark. A tool without a colour or thickness beeps. The colour and thickness lists show each choice\u{2019}s number. Before, you had to press the dot or the line symbol and choose.",
                "Move the bar: the bar has a dotted handle at its left end. Drag it and the bar goes where you want; the place is kept for every next picture (if that place is still on a screen). Double-click the handle, or press Settings, Quick Mark, \u{201C}Put it back under the picture\u{201D}, to return it under the picture. Before, it was always under the picture.",
                "Grey keys switch: Settings, Quick Mark, \u{201C}The marking bar\u{201D} has \u{201C}Show the grey keys beside the symbols\u{201D} (on). Switched off, the bar is 710 points wide instead of 800, and the hover label still shows each key. The bar changes size at once, also while it is open.",
                "Choose the buttons: the same section has one switch for each button of the bottom row (Send to iPhone, To iPhone Photos, Send to Anna, Save, Drag picture, Beautify, Style, Settings). A button you switch off disappears from the bar, but its key still works. Copy and Close always show. All bottom-row keys (\u{2318}I, \u{21E7}\u{2318}I, \u{21E7}\u{2318}M, \u{2318}S, \u{2318}B, \u{2318}W) now work also when their button is hidden.",
                "A gear symbol in the bottom row, after the palette, opens Settings on the Quick Mark page, the same as \u{2318} , does.",
                "AMS Launch Mate (0.18) gets six lines for Hand Over: Capture area, Capture window, Capture full screen, Text capture, Repeat last area and Open AMS Hand Over Mac. Type capture, screenshot, hand over, handover or quick mark.",
                "Settings by key: with the marking window open, press \u{2318} , (Command and comma) and Settings opens on the \u{201C}Quick Mark\u{201D} page, in front of the picture. Close Settings and you are back at the picture with your marks untouched. Before (0.19), \u{2318} , did nothing there; Settings was only in the menu bar menu.",
                "You can now start a capture from AMS Launch Mate: type capture and press Return. Behind it is a link, amshandover://capture/area, that starts an area capture exactly like \u{2303} \u{2325} Q (also /window, /full, /text and /repeat); amshandover://open shows the app\u{2019}s window. Before, a capture started only with the keys or the menu bar sign.",
                "Explaining labels: rest the pointer on any symbol of the bar (a tool, the colour dot, the thickness, every symbol of the bottom row, the zoom) and after a third of a second a small label appears under the bar. It shows the name in bold, the key in grey and one plain line saying what it does, for example \u{201C}Send to iPhone \u{2318}I \u{2014} Into the Hand Over list on the iPhone.\u{201D} Moving along the bar, the next label shows at once; a click or a key puts it away. Before, the Mac showed its own small yellow tip after about 1.5 seconds, with the name only.",
            ]),
            ("Changed", [
                "The bar under the picture is smaller: 800 points wide with the grey keys, 710 without (before 0.20: 1050) and two rows (before: three), about 65 points high (before: about 96). That is a quarter narrower and a third lower, so it covers much less of the picture.",
                "Top row: the ten tools are now symbols only, each with its small grey key letter: V Select, H Pan, Z Zoom, A Arrow, R Rectangle, L Line, P Pen, T Text, N Counter, C Crop. Before, every tool showed symbol, word and letter. Right after them the bar names the chosen tool in its own colour, for example \u{201C}Arrow\u{201D}, so one word is always on screen instead of ten.",
                "The colour is now one dot that shows the tool\u{2019}s current colour. Press it and a short list drops down with the six colours (Red, Orange, Yellow, Green, Blue, Black), with a tick on the chosen one. Before, six dots stood side by side in a row of their own.",
                "The thickness is now one line symbol that shows the current thickness. Press it and choose Thin, Medium or Thick, each drawn as a line of that thickness, with a tick on the chosen one. Before, it was a three-part switch with the words Thin | Medium | Thick.",
                "The colour dot and the thickness symbol appear only for tools that have them, as before, and they also change a selected mark. Behind them come the tool\u{2019}s own choices and its one-line hint, as before; they used to sit in a middle row, which is gone. Two hints are shorter: Select now reads \u{201C}Click a mark; drag moves it, Delete removes it.\u{201D} and Zoom \u{201C}Click zooms in, Option-click zooms out; drag a frame to zoom to it.\u{201D}",
                "Bottom row: every button is now a symbol with its small grey key, without its word. Before, each had its word. From the left: Send to iPhone (\u{2318}I), To iPhone Photos (\u{21E7}\u{2318}I), Send to Anna (\u{21E7}\u{2318}M), Save (\u{2318}S), Drag picture, Beautify (\u{2318}B), Style (opens its list).",
                "Zoom, Undo and Redo moved to the bottom row: the zoom slider with its percent, then Undo (\u{2318}Z) and Redo (\u{21E7}\u{2318}Z) as arrows. Before, they were at the right of the top row, with the words Undo and Redo.",
                "Copy is now a green symbol of two sheets with \u{2318}C, at the right end next to Close (a cross, \u{2318}W). After copying, it turns to a tick. Before, Copy was a large light-green button at the far left with the words Copy and Copied. Return and \u{2318}C still copy.",
                "Beautify is now a sparkles symbol that works as a switch: it is tinted and framed green while it is on, like the chosen tool. Before, it was a tick box with the word Beautify.",
                "Drag picture now shows a small picture under a hand; drag the finished picture out from it. Before, it showed the drawing hand in a green box, but the drawing hand is the Pan tool\u{2019}s symbol, so one symbol had two meanings. A green frame now means only \u{201C}chosen\u{201D} or \u{201C}switched on\u{201D}.",
                "How it works, Quick Mark: the parts \u{201C}Capture an area\u{201D}, \u{201C}Mark it\u{201D}, \u{201C}Beautify, history, sending\u{201D}, \u{201C}Copy, send, drag out\u{201D} and \u{201C}Keys\u{201D}, and \u{201C}Signs in this app\u{201D} describe the new bar.",
                "Settings, Quick Mark: the new section \u{201C}The marking bar\u{201D} sits above Beautify. The Beautify note now says \u{201C}the sparkles in the marking bar\u{201D} where it said a tick.",
                "The Mac app only: the keys \u{2303} \u{2325} Q/W/F/\u{00D6}/R and the iPhone and iPad (they stay at 0.15 (17)) are unchanged.",
            ]),
        ]),
        Release(version: "0.19", date: "7 December 2026", sections: [
            ("Changed", [
                "Text capture now works with the keys \u{2303} \u{2325} \u{00D6} (the \u{00D6} key, right of L). Before (0.18), it was \u{2303} \u{2325} T, which was also the key of your other app AMS Text Mate: whichever of the two apps started second got nothing when you pressed it. Now the two no longer clash. The other keys stay: Capture area \u{2303} \u{2325} Q, Capture window \u{2303} \u{2325} W, Capture full screen \u{2303} \u{2325} F, Repeat last area \u{2303} \u{2325} R. A key you record yourself in Settings, Keys is still kept; you have none saved, so the new key works straight after the update. How it works, Quick Mark, \u{201C}Read text\u{201D} and \u{201C}Keys\u{201D} name the new key.",
                "Settings, Keys now shows the names of the keys the way your Swedish keyboard has them: \u{00D6}, \u{00C4}, \u{00C5}, \u{00B4}, +, \u{00A8}, -, ', <, \u{00A7}. Before, these showed the American signs (the \u{00D6} key, for example, showed as \";\").",
                "For the record: earlier today \u{2303} \u{2325} F clashed with AMS Dictation Companion's \u{201C}Fix a word\u{201D}. Dictation Companion moved to \u{2303} \u{2325} \u{00C4}; Hand Over keeps \u{2303} \u{2325} F. AMS Code Check now warns every week when two of your apps take the same key.",
                "The Mac app only: the iPhone and iPad stay at 0.15 (17).",
            ]),
        ]),
        Release(version: "0.18", date: "7 December 2026", sections: [
            ("Changed", [
                "In the marking window's top row, Undo and Redo now show their keys in small grey letters after their names, like every other button: Undo \u{2318}Z, Redo \u{21E7}\u{2318}Z. Before (0.17), only the tools and the bottom row showed their keys; Undo and Redo showed theirs only when you held the pointer over them. The picture in How it works, Quick Mark, \u{201C}Copy, send, drag out\u{201D} was taken again, so it shows the new keys.",
                "The Mac app only: the iPhone and iPad stay at 0.15 (17).",
            ]),
        ]),
        Release(version: "0.17", date: "7 December 2026", sections: [
            ("Changed", [
                "The three steps on the Start page no longer have numbered circles 1, 2, 3. Before, the numbers made them read like one process in order, but they are three separate things. Now each step starts with a small picture of the device where you do it: an iPhone-and-iPad picture for \"On the iPhone or iPad, share \u{2026}\", and a Mac picture for the two Mac steps (press \u{2303} \u{2325} Q to take a screenshot; press Copy or Send to iPhone). Step 1 now says \"On the iPhone or iPad\"; before it said \"On the iPhone\".",
                "In the marking window, each button in the bottom row now shows its key in small grey letters after its name, the way the top row shows its tool letters: Copy \u{2318}C, Send to iPhone \u{2318}I, To iPhone Photos \u{21E7}\u{2318}I, Send to Anna \u{21E7}\u{2318}M, Save \u{2318}S, Beautify \u{2318}B, Close \u{2318}W. Before, the keys already worked (since 0.8), but you only saw them when you held the pointer over a button. On the green Copy button the key is white and slightly see-through, so it stays easy to read. Drag picture and Style have no key.",
                "How it works, Quick Mark, \u{201C}Copy, send, drag out\u{201D} has a new picture of the marking window with the keys. Before, it showed an older, shorter bar.",
                "The Mac app only: the iPhone and iPad stay at 0.15 (17).",
            ]),
        ]),
        Release(version: "0.16", date: "7 December 2026", sections: [
            ("Fixed", [
                "Taking a window with the keys \u{2303} \u{2325} W (or the menu line \"Capture window\") no longer locks up. Before, you clicked the window with the green frame and nothing happened: the click went to the app underneath, the screen stayed dark and the only way out was to quit AMS Hand Over Mac. Now the click takes the whole window and opens it for marking.",
                "Esc now always cancels a dark capture screen (area, window or text), also when another app has the keyboard. Before, Esc could stop working and the screen stayed dark.",
            ]),
            ("Changed", [
                "The Mac app jumps from 0.14 to 0.16: 0.15 was for the iPhone and iPad only (it let them send straight to each other). The look is the same.",
            ]),
        ]),
        Release(version: "0.14", date: "7 December 2026", sections: [
            ("Changed", [
                "When something has arrived, only the tray of the menu bar sign turns green; the pen keeps its normal colour. Before (0.11), the whole sign, pen and tray, turned green. It goes back to normal when you open the menu.",
                "The Mac app jumps from 0.11 to 0.14: 0.12 and 0.13 were for the iPhone and iPad only. 0.12 brought the iPad app, so files you send from the Mac now reach both your iPhone and your iPad.",
            ]),
        ]),
        Release(version: "0.11", date: "7 December 2026", sections: [
            ("Changed", [
                "When a picture, file or text has arrived, the whole menu bar sign (the pen in the tray) turns green. Before, a small green dot sat on its top right corner. It goes back to black by day and white by night when you open the menu, as the dot did.",
            ]),
        ]),
        Release(version: "0.10", date: "7 December 2026", sections: [
            ("New", [
                "A small green dot now sits on the menu bar sign when a file or text has arrived. It goes away when you open the menu. Before, only a sound and a notice told you.",
            ]),
            ("Changed", [
                "The pen-in-tray sign is drawn with a thicker line for the menu bar and the smallest icon sizes, so it stays clear when small. Before, the line was the same thin weight as the big icon.",
            ]),
        ]),
        Release(version: "0.9", date: "7 December 2026", sections: [
            ("New icon", [
                "The app icon and the menu bar sign now show a pen in the tray. Before, they showed an arrow going down into the tray. Nothing else changed.",
            ]),
        ]),
        Release(version: "0.8", date: "7 December 2026", sections: [
            ("New in the marking bar", [
                "Keys for the bottom row, written in each button's hint: \u{2318}C Copy (Return still works), \u{2318}I Send to iPhone, \u{21E7}\u{2318}I To iPhone Photos, \u{21E7}\u{2318}M Send to Anna, \u{2318}S Save, \u{2318}B Beautify on or off, \u{2318}W Close (Esc still works). Before, these buttons could only be clicked.",
                "While you type a text mark, \u{2318}C copies the text as usual and the other keys wait until you are done.",
            ]),
        ]),
        Release(version: "0.7", date: "7 December 2026", sections: [
            ("Names, so nothing is mixed up", [
                "The Mac app is now called AMS Hand Over Mac everywhere: under the icon, in its menu, in its windows and in the Mac's privacy list. Before, it was called AMS Hand Over, and the screen box still said AMS Quick Mark.",
                "The iPhone app is now called Hand Over iPhone under its icon, and AMS Hand Over iPhone in TestFlight. Quick Mark is a part of AMS Hand Over Mac, not a separate app.",
                "The box that says the Mac cannot see the screen now names AMS Hand Over Mac and tells you to quit and open the app once after switching it on.",
            ]),
        ]),
        Release(version: "0.5", date: "6 December 2026", sections: [
            ("New in marking", [
                "Straight help: hold Shift while you draw or drag an end of an arrow or line, and it snaps straight or to 45° steps. A Shift-drawn arrow comes out straight.",
                "Straighten: a button in the bar while an arrow is selected makes it straight again.",
                "Copies of marks: Option-drag a mark to move a copy (the original stays), or press \u{2318}D to duplicate the selected mark.",
                "A zoom slider in the bar (100% to 800%) with the zoom shown in per cent, and a Fit button that shows the whole picture again.",
                "Style sets: the Style menu saves the tool colours, the thickness and the options under a name (for example \u{201C}Bug report\u{201D}) and puts them back with one click; Remove deletes one.",
                "Beautify: a tick in the bar puts the finished picture on a calm background with rounded corners and a soft shadow. Choose the background (grey, white, blue, violet, sand) in Settings, Quick Mark.",
                "History: Recent pictures in the menu now keeps the last 20 marked pictures, and they open with their marks still editable. Before, it kept 5 finished pictures that opened without editable marks.",
            ]),
            ("New in capture", [
                "Timer capture: area or full screen in 3 or 5 seconds, so you can open a menu or a tooltip first. For an area you drag the frame first, then the countdown runs.",
                "Scrolling capture: drag an area, scroll the page slowly yourself, press Done: one tall picture of the whole page.",
                "Record an area: drag an area and it records a video (MP4) until you choose Stop recording in the menu or press Stop; it is saved in Movies, Hand Over.",
            ]),
            ("New in sending", [
                "To iPhone Photos: a button in the marking bar; the iPhone saves the picture straight into Photos.",
                "Send to Anna: a button that opens Messages with the marked picture and her filled in; you press Send there. Set the name and the phone number or email in Settings, Quick Mark, Quick send.",
            ]),
        ]),
        Release(version: "0.4", date: "6 December 2026", sections: [
            ("New", [
                "AMS Quick Mark is now part of AMS Hand Over. One Mac app, one menu bar symbol: take a screenshot of an area, a window or the whole screen, mark it with Arrow, Rectangle, Line, Pen, Text, Counter and Crop, then Copy, Save, drag it out or Send to iPhone.",
                "Send to iPhone in the marking window now goes straight from the same app. Before, Quick Mark had to hand the picture to a second app, AMS Hand Over Mac.",
                "The menu has the screenshot choices at the top (area, window, full screen, read text, repeat last area, open a picture, recent pictures); Settings has two new pages, Quick Mark and Keys.",
                "The Arrow is now always curved. Select it and drag the orange handle in the middle to bend it, or onto the straight line to flatten it. Before, arrows were straight only.",
                "New tools Pan (H) and Zoom (Z) next to Select. Zoom: click to zoom in, Option-click to zoom out, drag a frame to zoom to it; pinch, \u{2318}+ and \u{2318}\u{2212} also zoom, \u{2318}0 shows the whole picture. Pan: drag the picture, or hold Space and drag with any tool, or use two fingers. Select still moves, resizes and turns marks.",
                "The keys are the same as before: \u{2303}\u{2325}Q area, W window, F full screen, T read text, R repeat.",
            ]),
            ("Changed", [
                "How it works has a switch at the top: Hand Over, or Quick Mark. What's new lists the Quick Mark versions 0.1 to 0.3 below Hand Over's.",
                "The Start page now covers both: receiving from the iPhone and marking screenshots.",
                "The separate AMS Quick Mark app is no longer needed; remove it from the Mac so the two do not both listen to the same keys.",
            ]),
        ]),
        Release(version: "0.3", date: "6 December 2026", sections: [
            ("New", [
                "A welcome window with a Start page opens once after each update: what Hand Over does and what to do if you cannot see the menu bar symbol. Before, the app opened nothing and gave no hint.",
                "The menu bar symbol now asks the Mac for a place near the right edge, so a full menu bar no longer pushes it behind the notch.",
                "While the Hand Over window is open the app shows in the Dock; it goes back to the menu bar when the window closes.",
            ]),
        ]),
        Release(version: "0.2", date: "5 December 2026", sections: [
            ("New", [
                "Files now go into a folder for each day, like Downloads/Hand Over/2026-12-05. Before, they all went into one folder.",
                "Screenshots are renamed by date and time, for example \"Screenshot 2026-12-05 20.15.30.png\". Other files keep their name; the same name twice gets \" 2\", \" 3\".",
                "Text and links from the iPhone go straight onto the Mac clipboard, with a notice. The menu keeps them; click to copy again.",
                "Send to iPhone: drop files on the menu bar icon, choose Send to iPhone in the menu, or open a file with the app. The iPhone lists them to open or share.",
                "The Mac now tells the phone every minute that it is there, so the phone can show \"Mac last seen 2 min ago\".",
                "A quiet sound when something arrives; switch it off in Settings.",
                "The inbox copy is removed as soon as the file is moved. Nothing opens by itself.",
                "A clearer green for the app: the icon, the main button and the menu are now deep green.",
            ]),
            ("Changed", [
                "How it works has a part for each of the five things the app does, and Signs in this app lists every mark.",
            ]),
        ]),
        Release(version: "0.1", date: "5 December 2026", sections: [
            ("New", [
                "First version: a menu bar app that takes files sent from your iPhone with AMS Hand Over.",
                "Watches the iCloud Drive inbox, downloads files that are still in the cloud, and skips half-uploaded ones.",
                "Moves each file to Downloads/Hand Over (or the folder you choose), never overwriting: \" 2\", \" 3\" are added.",
                "Writes a receipt so the phone shows Delivered; a notice says \"Received n files\" with Show in Finder.",
                "The menu shows the last five files; Open at login can be switched on or off in Settings.",
            ]),
        ]),
    ]
}

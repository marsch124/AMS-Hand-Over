import SwiftUI

enum GuideData {
    static let parts: [GuidePart] = [
        GuidePart(title: "Receiving", symbol: "tray.and.arrow.down", colour: Palette.send, lines: [
            GuideLine("The app sits in the menu bar and watches the iCloud Drive inbox."),
            GuideLine("A file is taken only when it has fully arrived; the inbox copy is removed at once."),
            GuideLine("A quiet sound and a notice tell you it arrived; nothing ever opens by itself."),
        ]),
        GuidePart(title: "Day folders", symbol: "folder", colour: Palette.folder, lines: [
            GuideLine("Files go into Downloads/Hand Over/2026-12-05, one folder per day."),
            GuideLine("Screenshots are renamed \"Screenshot 2026-12-05 20.15.30.png\"; other files keep their name."),
            GuideLine("Same name twice? \" 2\", \" 3\" is added. Nothing is overwritten."),
        ]),
        GuidePart(title: "Text and links", symbol: "doc.on.clipboard", colour: Palette.news, lines: [
            GuideLine("Text or a link sent from the iPhone goes straight onto the Mac clipboard."),
            GuideLine("A notice says \"Copied to the clipboard\"; paste it anywhere."),
            GuideLine("The menu keeps the last five; click a text to copy it again."),
        ]),
        GuidePart(title: "Send to iPhone", symbol: "iphone.and.arrow.forward", colour: Palette.waiting, lines: [
            GuideLine("Drop files on the menu bar icon, or choose Send to iPhone in the menu."),
            GuideLine("In the Quick Mark editor, Send to iPhone carries the marked picture the same way."),
            GuideLine("They wait in iCloud; the iPhone app lists them to open or share."),
        ]),
        GuidePart(title: "The menu", symbol: "menubar.rectangle", colour: Palette.guide, lines: [
            GuideLine("The menu shows the last five items; click one to find it in Finder."),
            GuideLine("Every minute the Mac tells the phone it is there (\"Mac reachable?\")."),
            GuideLine("Settings and Quit AMS Hand Over are at the end of the menu."),
        ]),
    ]

    static let signs: [GuideSign] = [
        GuideSign(sample: .asset("TrayPen", Palette.send), meaning: "The menu bar sign, a pen in a tray: AMS Hand Over is watching the inbox, and marks pictures."),
        GuideSign(sample: .asset("TrayPen", Palette.delivered), meaning: "Only the tray of the menu bar sign turns green: something has arrived. The pen keeps its colour. It goes back when you open the menu."),
        GuideSign(sample: .symbol("doc.on.clipboard", Palette.news), meaning: "Clipboard in the menu: this text is on your clipboard; click to copy it again."),
        GuideSign(sample: .symbol("iphone.and.arrow.forward", Palette.waiting), meaning: "Send to iPhone: choose files, or drop them on the menu bar icon."),
        GuideSign(sample: .symbol("checkmark.circle.fill", Palette.delivered), meaning: "Green tick in Settings: the folder is ready to receive."),
        GuideSign(sample: .symbol("exclamationmark.triangle.fill", Palette.problem), meaning: "Red triangle: the inbox, the outbox or the folder cannot be reached; nothing is lost, it tries again."),
        GuideSign(sample: .symbol("ipad.and.iphone", Palette.waiting), meaning: "iPhone and iPad symbol on the Start page: you do this step on the iPhone or iPad."),
        GuideSign(sample: .symbol("desktopcomputer", Palette.guide), meaning: "Mac symbol on the Start page: you do this step on the Mac."),
        GuideSign(sample: .words("Show in Finder", Palette.folder), meaning: "Button on the notice: opens the received file in Finder."),
    ]

    static let releases: [Release] = [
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

import SwiftUI

enum GuideData {
    static let parts: [GuidePart] = [
        GuidePart(title: "Receiving", symbol: "tray.and.arrow.down", colour: Palette.send, lines: [
            GuideLine("The app sits in the menu bar and watches the iCloud Drive inbox."),
            GuideLine("A file is taken only when it has fully arrived; half-uploaded files wait."),
            GuideLine("Each file moves to your folder, and a receipt tells the phone it is delivered."),
        ]),
        GuidePart(title: "The folder", symbol: "folder", colour: Palette.folder, lines: [
            GuideLine("Files go to Downloads/Hand Over unless you choose another folder in Settings."),
            GuideLine("A file never overwrites another: a second \"Report.pdf\" becomes \"Report 2.pdf\"."),
            GuideLine("Open folder in the menu shows it in Finder."),
        ]),
        GuidePart(title: "The menu", symbol: "menubar.rectangle", colour: Palette.waiting, lines: [
            GuideLine("The menu shows the last five files received; click one to find it in Finder."),
            GuideLine("A notice \"Received n files\" appears with Show in Finder."),
            GuideLine("Settings and Quit AMS Hand Over are at the end of the menu."),
        ]),
    ]

    static let signs: [GuideSign] = [
        GuideSign(sample: .symbol("tray.and.arrow.down", Palette.send), meaning: "The menu bar sign: AMS Hand Over is watching the inbox."),
        GuideSign(sample: .symbol("checkmark.circle.fill", Palette.delivered), meaning: "Green tick in Settings: the folder is ready to receive."),
        GuideSign(sample: .symbol("exclamationmark.triangle.fill", Palette.problem), meaning: "Red triangle: the inbox or the folder cannot be reached; nothing is lost, it tries again."),
        GuideSign(sample: .words("Show in Finder", Palette.folder), meaning: "Button on the notice: opens the received file in Finder."),
    ]

    static let releases: [Release] = [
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

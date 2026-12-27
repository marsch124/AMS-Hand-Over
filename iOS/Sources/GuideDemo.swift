#if DEBUG
import SwiftUI
import Photos
import HandOverCore

/// Guide pictures and screen tests (DEBUG only): launch arguments that fill the app with invented things,
/// so the real screens can be photographed without anyone's files. Nothing is written to iCloud.
///   -hoDemo           invented screenshots, files from the Mac, Sent list and Mac line
///   -hoDemoMark       also opens the Mark screen on an invented picture with marks (-hoDemoSelect selects the arrow)
///   -hoDemoSettings   also opens Settings
///   -uiTest           no notification question at start (screen tests)
enum GuideDemo {
    static let args = ProcessInfo.processInfo.arguments
    static var on: Bool { args.contains("-hoDemo") }
    static var quiet: Bool { on || args.contains("-uiTest") }

    /// An invented app screen: a shop's order page with a name, an address and a few rows.
    static func page(size: CGSize = CGSize(width: 1179, height: 1500), title: String = "Invented Shop", tint: UIColor = .systemBlue) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { c in
            UIColor.white.setFill(); c.fill(CGRect(origin: .zero, size: size))
            tint.setFill(); c.fill(CGRect(x: 0, y: 0, width: size.width, height: 170))
            func text(_ s: String, _ y: CGFloat, _ font: UIFont, _ col: UIColor = .darkGray, x: CGFloat = 60) {
                (s as NSString).draw(at: CGPoint(x: x, y: y), withAttributes: [.font: font, .foregroundColor: col])
            }
            text(title, 55, .boldSystemFont(ofSize: 64), .white)
            text("Order 1042", 230, .boldSystemFont(ofSize: 58), .black)
            text("Alex Example", 330, .systemFont(ofSize: 48))
            text("12 Sample Street, Exampletown", 400, .systemFont(ofSize: 48))
            for (i, row) in ["Oat milk  2 \u{00D7} 19.90", "Coffee beans  1 \u{00D7} 89.00", "Rye bread  1 \u{00D7} 32.50"].enumerated() {
                let y = 560 + CGFloat(i) * 150
                UIColor(white: 0.94, alpha: 1).setFill(); c.fill(CGRect(x: 40, y: y - 30, width: size.width - 80, height: 120))
                text(row, y, .systemFont(ofSize: 50), .black)
            }
            UIColor.systemGreen.setFill(); c.fill(CGRect(x: 60, y: 1080, width: size.width - 120, height: 140))
            text("Pay 161.30", 1115, .boldSystemFont(ofSize: 58), .white, x: size.width / 2 - 150)
        }
    }

    static var dir: URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("GuideDemo", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    static func file(_ name: String, _ image: UIImage) -> URL {
        let u = dir.appendingPathComponent(name)
        try? image.pngData()?.write(to: u)
        return u
    }

    static func sent(_ name: String, kind: ItemKind, minutesAgo: Double, delivered: Bool, to: String? = nil) -> SentRecord? {
        let at = Date().addingTimeInterval(-minutesAgo * 60).timeIntervalSinceReferenceDate
        var d: [String: Any] = ["id": UUID().uuidString, "name": name, "inboxName": name, "size": 245_000, "sentAt": at,
                                "status": delivered ? "delivered" : "waiting", "kind": kind.rawValue, "from": "iPhone"]
        if delivered { d["savedAs"] = name; d["deliveredAt"] = at + 20 }
        if let to { d["to"] = to }
        guard let data = try? JSONSerialization.data(withJSONObject: d) else { return nil }
        return try? JSONDecoder().decode(SentRecord.self, from: data)
    }
}

extension PhoneModel {
    func loadDemo() {
        let now = Date()
        macText = "Mac last seen just now"; macFresh = true
        if GuideDemo.args.contains("-hoDemoAway") { macText = "Mac last seen 14 min ago"; macFresh = false }
        shots = [UIColor.systemBlue, .systemOrange, .systemPurple, .systemGreen].enumerated().map { i, c in
            ShotThumb(asset: PHAsset(), image: GuideDemo.page(title: ["Invented Shop", "Sample Notes", "Example Mail", "Demo Map"][i], tint: c), demoID: "demo\(i)")
        }
        let report = GuideDemo.file("Invented report.png", GuideDemo.page(title: "Invented Report", tint: .systemIndigo))
        let plan = GuideDemo.file("Sample plan.png", GuideDemo.page(title: "Sample Plan", tint: .systemPink))
        fromMac = [FromMacItem(url: report, size: 182_000, date: now.addingTimeInterval(-300)),
                   FromMacItem(url: plan, size: 96_000, date: now.addingTimeInterval(-7200), savedToPhotos: true)]
        newNames = [report.lastPathComponent]
        records = [GuideDemo.sent("Screenshot 2026-12-15 10.27.41.png", kind: .screenshot, minutesAgo: 1, delivered: false),
                   GuideDemo.sent("Invented menu.pdf", kind: .file, minutesAgo: 50, delivered: true)].compactMap { $0 }
    }
}
#endif

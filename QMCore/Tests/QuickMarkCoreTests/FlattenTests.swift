import XCTest
@testable import QuickMarkCore

final class FlattenTests: XCTestCase {
    /// A Retina screen keeps its pixels; the file name carries date and seconds.
    func testPixelSizeAndFileName() {
        let size = Flatten.pixelSize(points: (300, 200.5), scale: 2)
        XCTAssertEqual(size.width, 600)
        XCTAssertEqual(size.height, 401)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let date = cal.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 20, minute: 15, second: 42))!
        XCTAssertEqual(Flatten.fileName(for: date, calendar: cal, timeZone: cal.timeZone), "Quick Mark 2026-12-05 at 20.15.42.png")
    }
}

import XCTest
@testable import QuickMarkCore

final class GeometryTests: XCTestCase {
    /// A line going right: the two wings sit left of the tip, mirrored above and below the line.
    func testArrowHeadWingsMirrorTheLine() throws {
        let (a, b) = try XCTUnwrap(Geometry.arrowHead(from: MarkPoint(0, 0), to: MarkPoint(100, 0), strokeWidth: 4))
        XCTAssertLessThan(a.x, 100)
        XCTAssertEqual(a.x, b.x, accuracy: 0.001)
        XCTAssertEqual(a.y, -b.y, accuracy: 0.001)
        XCTAssertNil(Geometry.arrowHead(from: MarkPoint(0, 0), to: MarkPoint(1, 0), strokeWidth: 4))
    }
}

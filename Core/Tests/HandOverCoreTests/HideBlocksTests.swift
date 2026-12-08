import XCTest
@testable import HandOverCore

final class HideBlocksTests: XCTestCase {
    // Rule: Hide blocks are the shorter side / 60 picture pixels, at least 10.
    func testBlockSize() {
        XCTAssertEqual(HideBlocks.blockSize(width: 300, height: 400), 10)
        XCTAssertEqual(HideBlocks.blockSize(width: 1170, height: 2532), 19)
        XCTAssertEqual(HideBlocks.blockSize(width: 4032, height: 3024), 50)
    }
}

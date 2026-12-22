import XCTest
@testable import SleepTune

final class UsualRangeTests: XCTestCase {
    private let oneToTwentyOne = (1...21).map(Double.init)

    func testNeedsTenNights() {
        XCTAssertNil(UsualRange(Array(repeating: 50, count: 9), step: 1))
        XCTAssertNotNil(UsualRange(Array(repeating: 50, count: 10), step: 1))
    }

    func testIsTheMiddleEightyPercent() throws {
        let range = try XCTUnwrap(UsualRange(oneToTwentyOne.shuffled(), step: 1))
        XCTAssertEqual(range.low, 3, accuracy: 0.001)
        XCTAssertEqual(range.high, 19, accuracy: 0.001)
        XCTAssertEqual(range.median, 11)
    }

    /// 19.4 is written "19", the same as the range's end.
    func testAValueThatReadsTheSameAsTheEdgeIsInside() throws {
        let range = try XCTUnwrap(UsualRange(oneToTwentyOne, step: 1))
        XCTAssertEqual(range.side(of: 19.4), .inside)
        XCTAssertEqual(range.side(of: 19.6), .above)
        XCTAssertEqual(range.side(of: 2.4), .below)
    }

    func testDotIsNeverOnTheWrongSideOfTheEdge() throws {
        let range = try XCTUnwrap(UsualRange(oneToTwentyOne, step: 1))
        XCTAssertEqual(range.position(of: 19.4), 1)
        XCTAssertGreaterThanOrEqual(range.position(of: 19.6), 1.2)
        XCTAssertLessThanOrEqual(range.position(of: 2.4), -0.2)
        XCTAssertEqual(range.position(of: 11), 0.5, accuracy: 0.001)
    }

    func testAMonthOfZeros() throws {
        let range = try XCTUnwrap(UsualRange(Array(repeating: 0, count: 30), step: 1))
        XCTAssertEqual(range.position(of: 0), 0.5)
        XCTAssertEqual(range.side(of: 1), .above)
    }
}

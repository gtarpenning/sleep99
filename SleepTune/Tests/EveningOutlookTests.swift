import XCTest
@testable import SleepTune

final class EveningOutlookTests: XCTestCase {
    /// Every fifth evening is hot, and the heart beats 4 faster in the sleep after it.
    private func nights(_ count: Int, hot: Double = 14) -> [NightSummary] {
        NightFixture.nights(count) { index in
            let isHot = index.isMultiple(of: 5)
            return ["Overnight Heart Rate": isHot ? 54 : 50, NightSummary.eveningRiseKey: isHot ? hot : Double(index % 3)]
        }
    }

    func testLearnsWhatFollowsHotEvenings() throws {
        let outlook = try XCTUnwrap(EveningOutlook(past: nights(100)))
        XCTAssertEqual(outlook.sleepRise, 4)
        XCTAssertEqual(outlook.otherRise, 0)
        XCTAssertTrue(outlook.isHot(14))
        XCTAssertFalse(outlook.isHot(2))
    }

    func testEvenWeeksDoNotMakeSmallDifferencesHot() throws {
        let outlook = try XCTUnwrap(EveningOutlook(past: nights(100, hot: 3)))
        XCTAssertEqual(outlook.threshold, 5)
        XCTAssertNil(outlook.sleepRise)
    }

    func testNeedsTwoWeeks() { XCTAssertNil(EveningOutlook(past: nights(13))) }
}

import XCTest
@testable import SleepTune

final class MetricProfilesTests: XCTestCase {
    private let stats = MetricStats(values: [40, 48, 52, 56, 60, 68, 76, 84])

    func testTargetIsTheBestQuarterOfNights() throws {
        XCTAssertEqual(try XCTUnwrap(effectiveBaseline(name: "HRV", stats: stats)), 70, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(effectiveBaseline(name: "Overnight Heart Rate", stats: stats)), 51, accuracy: 0.001)
    }

    func testTargetForDeviationsIsTheAverage() throws {
        XCTAssertEqual(try XCTUnwrap(effectiveBaseline(name: "Wrist Temperature", stats: stats)), stats.avg, accuracy: 0.001)
    }

    func testSleepTargetIsNeverUnderEightHours() {
        XCTAssertEqual(effectiveBaseline(name: "Sleep Duration", stats: MetricStats(values: [6, 6.5, 7])), 8)
    }

    func testNoTargetWithoutHistory() {
        XCTAssertNil(effectiveBaseline(name: "HRV", stats: nil))
    }
}

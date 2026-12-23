import XCTest
@testable import SleepTune

final class SmoothCurveTests: XCTestCase {
    /// Two inputs that wander over -1 to 1; the outcome bends with one and ignores the other.
    private let inputs: [[Double?]] = (0..<150).map { [sin(Double($0) * 0.7), cos(Double($0) * 1.3)] }
    private var outcomes: [Double] { inputs.map { 3 * ($0[0] ?? 0) + 2 * ($0[0] ?? 0) * ($0[0] ?? 0) } }

    func testFollowsABend() throws {
        let curve = try XCTUnwrap(SmoothCurve(inputs: inputs, outcomes: outcomes))
        XCTAssertEqual(curve.value([0.8, 0]), 3.7, accuracy: 0.4)
        XCTAssertEqual(curve.value([-0.8, 0]), -1.1, accuracy: 0.4)
        XCTAssertEqual(curve.value([0.5, 0.9]), curve.value([0.5, -0.9]), accuracy: 0.3)
    }

    /// `misses` promises what training again without that example would show.
    func testMissesAreThoseOfAnExampleLeftOut() throws {
        // Even outcomes, and two copies of each input, so leaving one out changes neither scale nor average.
        let base = (0..<40).map { [Double($0 % 20) - 9.5] as [Double?] }
        let values = (0..<40).map { $0 < 20 ? 1.0 : -1.0 }
        let full = try XCTUnwrap(SmoothCurve(inputs: base, outcomes: values))
        var fewer = base, fewerValues = values
        fewer.remove(at: 7)
        fewerValues.remove(at: 7)
        let without = try XCTUnwrap(SmoothCurve(inputs: fewer, outcomes: fewerValues))
        XCTAssertEqual(full.misses[7], values[7] - without.value(base[7]), accuracy: 0.05)
    }

    func testUnknownCountsAsTheMiddle() throws {
        let curve = try XCTUnwrap(SmoothCurve(inputs: inputs, outcomes: outcomes))
        let middle = try XCTUnwrap(TrendMath.median(inputs.compactMap { $0[0] }))
        XCTAssertEqual(curve.value([nil, 0]), curve.value([middle, 0]), accuracy: 1e-9)
    }

    func testNothingToLearnFrom() {
        XCTAssertNil(SmoothCurve(inputs: [], outcomes: []))
        XCTAssertNil(SmoothCurve(inputs: inputs, outcomes: inputs.map { _ in 5 }))
    }
}

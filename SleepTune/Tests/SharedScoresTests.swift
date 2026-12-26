import XCTest
@testable import SleepTune

final class SharedScoresTests: XCTestCase {
    private let first = SharedScores.Night(day: "2026-12-20", recovery: 0, sleep: 81, score: 56)
    private let second = SharedScores.Night(day: "2026-12-21", recovery: 74.5, sleep: 82, score: 78)

    func testEncodesSortedNightsAndOmitsUnscoredRecovery() throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try SharedScores.write([second, first], build: "17", to: file, now: Date(timeIntervalSince1970: 0))

        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        XCTAssertEqual(json["version"] as? Int, 1)
        XCTAssertEqual(json["build"] as? String, "17")
        XCTAssertEqual(json["updatedAt"] as? String, "1970-01-01T00:00:00Z")
        let nights = try XCTUnwrap(json["nights"] as? [[String: Any]])
        XCTAssertEqual(nights.compactMap { $0["day"] as? String }, [first.day, second.day])
        XCTAssertNil(nights.first?["recovery"])
        XCTAssertEqual(nights.last?["recovery"] as? Double, 74.5)
        XCTAssertEqual(nights.last?["sleep"] as? Double, 82)
        XCTAssertEqual(nights.last?["score"] as? Double, 78)
    }

    func testUnchangedContentIsNotRewritten() throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        try SharedScores.write([second, first], build: "17", to: file, now: Date(timeIntervalSince1970: 0))
        let initial = try Data(contentsOf: file)
        try SharedScores.write([first, second], build: "17", to: file, now: Date(timeIntervalSince1970: 60))
        XCTAssertEqual(try Data(contentsOf: file), initial)
        try SharedScores.write([first, second], build: "18", to: file, now: Date(timeIntervalSince1970: 60))
        XCTAssertNotEqual(try Data(contentsOf: file), initial)
    }
}

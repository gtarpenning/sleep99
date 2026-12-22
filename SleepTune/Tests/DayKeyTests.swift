import XCTest
@testable import SleepTune

final class DayKeyTests: XCTestCase {
    private func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    func testKeyIsTheLocalDayInEveryZone() {
        for zone in ["America/Los_Angeles", "UTC", "Europe/Berlin", "Asia/Tokyo", "Pacific/Auckland"] {
            let cal = calendar(zone)
            let midnight = cal.date(from: DateComponents(year: 2026, month: 12, day: 3))!
            XCTAssertEqual(DayKey.string(for: midnight, calendar: cal), "2026-12-03", zone)
            XCTAssertEqual(DayKey.string(for: midnight.addingTimeInterval(23.5 * 3600), calendar: cal), "2026-12-03", zone)
            XCTAssertEqual(DayKey.date(from: "2026-12-03", calendar: cal), midnight, zone)
        }
    }

    func testMigratesTimestampsWrittenEastAndWestOfGreenwich() {
        XCTAssertEqual(DayKey.migrating("2026-12-03T08:00:00Z"), "2026-12-03")   // Los Angeles
        XCTAssertEqual(DayKey.migrating("2026-12-03T00:00:00Z"), "2026-12-03")   // UTC
        XCTAssertEqual(DayKey.migrating("2026-12-02T23:00:00Z"), "2026-12-03")   // Berlin
        XCTAssertEqual(DayKey.migrating("2026-12-02T15:00:00Z"), "2026-12-03")   // Tokyo
    }

    func testNewKeysPassThroughMigration() {
        XCTAssertEqual(DayKey.migrating("2026-12-03"), "2026-12-03")
    }

    func testDurationsRoundToTheNearestMinute() {
        XCTAssertEqual(DurationText.hoursMinutes(7.2), "7h 12m")
        XCTAssertEqual(DurationText.hoursMinutes(7.9999), "8h 0m")
    }
}

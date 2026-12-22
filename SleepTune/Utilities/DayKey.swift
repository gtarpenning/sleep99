import Foundation

/// `yyyy-MM-dd` storage keys for calendar days, in the device's time zone.
///
/// `ISO8601DateFormatter` works in UTC unless told otherwise. Keys built that
/// way land on the wrong day east of Greenwich, so a trip abroad would file one
/// night over another.
enum DayKey {
    static func string(for date: Date, calendar: Calendar = .current) -> String {
        formatter(calendar.timeZone).string(from: date)
    }

    /// Local midnight of the day a key names.
    static func date(from key: String, calendar: Calendar = .current) -> Date? {
        formatter(calendar.timeZone).date(from: key)
    }

    /// Converts the older form, local midnight written as a full UTC timestamp.
    /// The zone it was written in isn't recorded, but midnight falls in the UTC
    /// morning west of Greenwich and in the UTC afternoon or evening east of it.
    static func migrating(_ legacy: String) -> String {
        guard let midnight = ISO8601DateFormatter().date(from: legacy) else { return legacy }
        return formatter(.gmt).string(from: midnight.addingTimeInterval(11 * 3600))
    }

    private static func formatter(_ timeZone: TimeZone) -> ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        formatter.timeZone = timeZone
        return formatter
    }
}

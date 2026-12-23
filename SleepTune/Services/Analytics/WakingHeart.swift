import Foundation

/// Heart rate while awake and not working out, ready to be compared with what is usual.
struct WakingHeart: Sendable {
    static let historyDays = 28
    /// A break in sleep this long still belongs to the same night.
    private static let sleepGap: TimeInterval = 45 * 60
    private static let aroundSleep: TimeInterval = 10 * 60
    private static let beforeWorkout: TimeInterval = 5 * 60
    /// The heart stays fast long after a workout.
    private static let afterWorkout: TimeInterval = 3600

    private let rows: [WakingHeartModel.Row]
    private let sleeps: [DateInterval]
    private let watchStarts: [Date]
    private let calendar: Calendar

    /// - Parameters:
    ///   - asleep: Every stretch of sleep in the span, in any order.
    ///   - watchStarts: When each new watch was first worn. Models read a still wrist differently, by up to
    ///     six beats a minute, so nothing is compared across them.
    init(slices: [WakingSlice], asleep: [DateInterval], workouts: [DateInterval], watchStarts: [Date] = [], calendar: Calendar = .current) {
        self.calendar = calendar
        self.watchStarts = watchStarts
        sleeps = Self.merged(asleep, gap: Self.sleepGap)
        let left = Self.merged(
            sleeps.map { DateInterval(start: $0.start - Self.aroundSleep, end: $0.end + Self.aroundSleep) }
                + workouts.map { DateInterval(start: $0.start - Self.beforeWorkout, end: $0.end + Self.afterWorkout) },
            gap: 0
        )
        var next = 0
        rows = slices.sorted { $0.start < $1.start }.filter { slice in
            while next < left.count, left[next].end < slice.start { next += 1 }
            return next == left.count || slice.start < left[next].start
        }.map { WakingHeartModel.Row($0, timeZone: calendar.timeZone) }
    }

    /// The evening before `night`, until an hour before sleep, or until `now` when still awake.
    /// - Parameter night: The date of the morning after, as everywhere in the app.
    func evening(before night: Date, now: Date = Date()) -> EveningHeart? {
        let morning = calendar.startOfDay(for: night)
        guard let day = calendar.date(byAdding: .day, value: -1, to: morning),
              let start = calendar.date(bySettingHour: EveningHeart.startHour, minute: 0, second: 0, of: day),
              let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: morning) else { return nil }
        let sleep = sleeps.filter { $0.start > start && $0.start < noon }.max { $0.duration < $1.duration }
        // Awake past noon without sleep: the watch was off, and there is no telling where the evening ended.
        guard let end = sleep.map({ $0.start - EveningHeart.windDown }) ?? (now < noon ? now : nil), end > start,
              let model = usual(before: day, wornSince: watchStarts.last { $0 < end }) else { return nil }
        return EveningHeart(points: rows(from: start, to: end).map {
            EveningHeart.Point(start: $0.start, heartRate: $0.heartRate, expected: model.expected($0))
        })
    }

    /// What was usual in the four weeks before `day`, which itself is left out so it can be compared.
    private func usual(before day: Date, wornSince start: Date?) -> WakingHeartModel? {
        calendar.date(byAdding: .day, value: -Self.historyDays, to: day).flatMap {
            WakingHeartModel(rows(from: max($0, start ?? $0), to: day))
        }
    }

    private func rows(from start: Date, to end: Date) -> ArraySlice<WakingHeartModel.Row> {
        let first = firstIndex(since: start)
        return rows[first..<max(first, firstIndex(since: end))]
    }

    private func firstIndex(since date: Date) -> Int {
        var low = 0, high = rows.count
        while low < high {
            let middle = (low + high) / 2
            if rows[middle].start < date { low = middle + 1 } else { high = middle }
        }
        return low
    }

    private static func merged(_ intervals: [DateInterval], gap: TimeInterval) -> [DateInterval] {
        intervals.sorted { $0.start < $1.start }.reduce(into: []) { merged, next in
            if let last = merged.last, next.start.timeIntervalSince(last.end) <= gap {
                merged[merged.count - 1] = DateInterval(start: last.start, end: max(last.end, next.end))
            } else {
                merged.append(next)
            }
        }
    }
}

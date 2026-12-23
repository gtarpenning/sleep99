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
    /// 25 minutes with the watch on.
    private static let fewestSlices = 5
    private static let fewestBedtimes = 3
    /// Shorter sleep in the evening is a nap.
    private static let longestNap: TimeInterval = 3 * 3600

    /// Awake and not working out.
    private let rows: [WakingHeartModel.Row]
    /// Everything the watch read, oldest first.
    private let slices: [WakingSlice]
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
        self.slices = slices.sorted { $0.start < $1.start }
        rows = self.slices.filter { slice in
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
        let sleep = mainSleep(before: noon, after: start)
        // Awake past noon without sleep: the watch was off, and there is no telling where the evening ended.
        guard let end = sleep.map({ $0.start - EveningHeart.windDown }) ?? (now < noon ? now : nil), end > start,
              let model = usual(before: day, wornSince: watchStarts.last { $0 < end }) else { return nil }
        return EveningHeart(points: rows(from: start, to: end).map {
            EveningHeart.Point(start: $0.start, heartRate: $0.heartRate, expected: model.expected($0))
        })
    }

    /// What was known about `night` at some moment before it.
    /// - Parameter night: The date of the morning after.
    func readings(before night: Date, at moment: ForecastReadings.Moment) -> ForecastReadings? {
        sleep(endingOn: night).flatMap { readings(before: night, asleepAt: $0.start, now: $0.start - moment.lead) }
    }

    /// What is known now about a night that starts at `bedtime`.
    func readings(before night: Date, asleepAt bedtime: Date, now: Date) -> ForecastReadings? {
        guard let day = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: night)) else { return nil }
        func stats(hours: Double, minimum: Int) -> MetricStats? {
            let rates = Self.part(of: slices, by: \.start, from: now - hours * 3600, to: now).map(\.heartRate)
            return rates.count >= minimum ? MetricStats(values: rates) : nil
        }
        let model = usual(before: day, wornSince: watchStarts.last { $0 < bedtime })
        func rise(from far: Double, to near: Double) -> Double? {
            guard let model else { return nil }
            let part = rows(from: now - far * 3600, to: now - near * 3600)
            return part.count >= Self.fewestSlices ? TrendMath.median(part.map { $0.heartRate - model.expected($0) }) : nil
        }
        var readings = ForecastReadings()
        // A night without the watch leaves no telling when the day began.
        readings.hoursAwake = sleep(endingOn: day).map { bedtime.timeIntervalSince($0.end) / 3600 }
        readings.low3 = stats(hours: 3, minimum: Self.fewestSlices)?.percentile(0.1)
        readings.low6 = stats(hours: 6, minimum: Self.fewestSlices)?.percentile(0.1)
        readings.lowLastHour = stats(hours: 1, minimum: Self.fewestSlices - 1)?.percentile(0.2)
        readings.lastHour = stats(hours: 1, minimum: Self.fewestSlices)?.percentile(0.5)
        readings.riseAfternoon = rise(from: 7, to: 4)
        readings.riseMidday = rise(from: 12, to: 7)
        return readings
    }

    /// When this person tends to fall asleep before a day like `night`; weekends run later for most.
    func usualBedtime(before night: Date) -> Date? {
        let morning = calendar.startOfDay(for: night), type = DayType.classify(wakeDate: morning, calendar: calendar)
        let nights = (1...Self.historyDays).compactMap { calendar.date(byAdding: .day, value: -$0, to: morning) }
        let offsets = nights.filter { DayType.classify(wakeDate: $0, calendar: calendar) == type }
            .compactMap { night in sleep(endingOn: night).map { $0.start.timeIntervalSince(night) } }
        guard offsets.count >= Self.fewestBedtimes, let middle = TrendMath.median(offsets) else { return nil }
        return morning + middle
    }

    /// Whether the night is over, or well under way.
    func hasSlept(before night: Date) -> Bool {
        sleep(endingOn: night).map { $0.duration > Self.longestNap } ?? false
    }

    private func sleep(endingOn night: Date) -> DateInterval? {
        let morning = calendar.startOfDay(for: night)
        guard let day = calendar.date(byAdding: .day, value: -1, to: morning),
              let start = calendar.date(bySettingHour: EveningHeart.startHour, minute: 0, second: 0, of: day),
              let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: morning) else { return nil }
        return mainSleep(before: noon, after: start)
    }

    private func mainSleep(before noon: Date, after start: Date) -> DateInterval? {
        sleeps.filter { $0.start > start && $0.start < noon }.max { $0.duration < $1.duration }
    }

    /// What was usual in the four weeks before `day`, which itself is left out so it can be compared.
    private func usual(before day: Date, wornSince start: Date?) -> WakingHeartModel? {
        calendar.date(byAdding: .day, value: -Self.historyDays, to: day).flatMap {
            WakingHeartModel(rows(from: max($0, start ?? $0), to: day))
        }
    }

    private func rows(from start: Date, to end: Date) -> ArraySlice<WakingHeartModel.Row> {
        Self.part(of: rows, by: \.start, from: start, to: end)
    }

    /// - Parameter sorted: Oldest first.
    private static func part<Item>(of sorted: [Item], by date: (Item) -> Date, from start: Date, to end: Date) -> ArraySlice<Item> {
        func first(since limit: Date) -> Int {
            var low = 0, high = sorted.count
            while low < high {
                let middle = (low + high) / 2
                if date(sorted[middle]) < limit { low = middle + 1 } else { high = middle }
            }
            return low
        }
        let index = first(since: start)
        return sorted[index..<max(index, first(since: end))]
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

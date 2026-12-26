import Foundation
import Observation

/// Walks HealthKit backwards night by night and fills `NightRecordStore`.
///
/// Runs once after install (or after the store is rebuilt), resumes from a
/// persisted cursor if the app is killed or HealthKit locks, and stops after
/// `maxNights` or `emptyRunLimit` nights in a row with no sleep data. Work is batched with yields
/// so the dashboard stays responsive.
@MainActor
@Observable
final class HistoryBackfill {
    enum State: Equatable {
        case idle
        case running(done: Int, estimatedTotal: Int)
        case complete(nights: Int)
    }

    nonisolated static let completeKey = "backfill.complete"
    nonisolated static let cursorKey   = "backfill.cursorOffset"
    nonisolated static let wakeTopUpKey = "backfill.wakeTimeTopUpDone"
    nonisolated static let medianTopUpKey = "backfill.medianHRTopUpDone"
    nonisolated static let medianCursorKey = "backfill.medianHRTopUpCursor"
    nonisolated static let workoutTopUpKey = "backfill.workoutTopUpDone"
    nonisolated static let hrvTopUpKey = "backfill.overnightHRVTopUpDone"
    nonisolated static let eveningTopUpKey = "backfill.forecastTopUpDone"
    /// Set once the import goes back `maxNights`; it used to stop after a year.
    nonisolated static let longKey = "backfill.longDone"
    nonisolated static let rescoreKey = "backfill.stressRescoreDone"
    /// The first day Health shared when it was last read; missing when it shared everything.
    nonisolated static let limitKey = "backfill.historyLimit"
    static let wakeTopUpNights = 120
    /// What the forecast learns from: a year, and the 90 nights it is judged on.
    static let maxNights   = ForecastRecord.history
    /// Long enough to look past a holiday without the watch.
    static let emptyRunLimit = 30
    static let batchSize   = 14

    private(set) var state: State = .idle
    /// Called once the scores of older nights have changed.
    var onRescored: (() async -> Void)?

    private let healthKitClient: HealthKitClient
    private let scoreEngine: SleepScoreEngine
    private let store: NightRecordStore
    private let defaults = UserDefaults.standard
    private var task: Task<Void, Never>?

    init(healthKitClient: HealthKitClient, scoreEngine: SleepScoreEngine, store: NightRecordStore) {
        self.healthKitClient = healthKitClient
        self.scoreEngine = scoreEngine
        self.store = store
    }

    var isComplete: Bool { defaults.bool(forKey: Self.completeKey) }

    /// Starts (or resumes) the backfill if it hasn't completed. Safe to call repeatedly.
    func startIfNeeded() {
        if task == nil, isComplete, !defaults.bool(forKey: Self.longKey) { forgetProgress() }
        defaults.set(true, forKey: Self.longKey)
        let topUps = [Self.wakeTopUpKey, Self.medianTopUpKey, Self.workoutTopUpKey, Self.hrvTopUpKey, Self.eveningTopUpKey, Self.rescoreKey]
        let isPending = !isComplete || !topUps.allSatisfy(defaults.bool(forKey:))
        guard task == nil, isPending else { return }
        task = Task {
            if !isComplete { await run() }
            await topUpWakeTimes()
            await topUpWorkouts()   // One quick query; before the slow pass.
            await topUpMedians()
            await topUpOvernightHRV()
            await rescore()
            await topUpEvenings()
            // A cancelled run was replaced by `rebuild`; `task` is the new one.
            if !Task.isCancelled { task = nil }
        }
    }

    /// Someone who first shared only their recent history can share the rest later.
    /// Looks for the nights that adds; the ones already stored are kept.
    func resumeIfMoreIsShared() async {
        guard let limit = try? await healthKitClient.historyLimit() else { return }
        let before = defaults.object(forKey: Self.limitKey) as? Date
        let isMore = before.map { limit.date ?? .distantPast < $0 - 86_400 } ?? false
        // In the middle of an import: look again next time.
        guard !isMore || (isComplete && task == nil) else { return }
        defaults.set(limit.date, forKey: Self.limitKey)
        if isMore { startOver() }
    }

    private func startOver() {
        forgetProgress()
        startIfNeeded()
    }

    /// The nights already stored are kept and skipped.
    private func forgetProgress() {
        defaults.set(false, forKey: Self.completeKey)
        defaults.set(0, forKey: Self.cursorKey)
        defaults.set(false, forKey: Self.rescoreKey)
        defaults.set(false, forKey: Self.eveningTopUpKey)
        state = .idle
    }

    /// Imported nights are scored one by one, before there is a past to compare them
    /// with. Once all of them are in, this adds their stress and puts the scores right.
    /// Picks up where it stopped if the app is closed or HealthKit is locked.
    private func rescore() async {
        guard isComplete, defaults.bool(forKey: Self.medianTopUpKey),
              !defaults.bool(forKey: Self.rescoreKey), !Task.isCancelled,
              await healthKitClient.authorizationState() == .authorized else { return }
        do {
            try await StressHistory.fill(store, client: healthKitClient)
            try await HRVSteadiness.fill(store)
        } catch { return }
        guard !Task.isCancelled else { return }
        await ScoreHistory.refresh(store, engine: scoreEngine)
        defaults.set(true, forKey: Self.rescoreKey)
        await onRescored?()
    }

    /// One-time pass over nights saved when "Overnight Heart Rate" was still an
    /// average and flights weren't kept: replaces the former with the median and
    /// fills in the previous day's activity. Newest first; picks up where it stopped if the app is closed or
    /// HealthKit is locked.
    private func topUpMedians() async {
        guard isComplete, !defaults.bool(forKey: Self.medianTopUpKey),
              await healthKitClient.authorizationState() == .authorized else { return }
        let nights = (try? await store.records(from: .distantPast, to: Date())) ?? []
        let cursor = defaults.string(forKey: Self.medianCursorKey)
        for night in nights.reversed() where cursor.map({ night.key < $0 }) ?? true {
            guard !Task.isCancelled else { return }
            let previousDay = Calendar.current.date(byAdding: .day, value: -1, to: night.night) ?? night.night
            let median: Double?
            do {
                median = TrendMath.median(try await healthKitClient.fetchSleepingHeartRate(for: night.night).map(\.value))
            } catch { return }
            let activity = await healthKitClient.fetchActivitySnapshot(for: previousDay)
            try? await store.update(key: night.key) { $0.applyTopUp(medianHR: median, activity: activity) }
            defaults.set(night.key, forKey: Self.medianCursorKey)
            await Task.yield()
        }
        defaults.set(true, forKey: Self.medianTopUpKey)
        defaults.removeObject(forKey: Self.medianCursorKey)
    }

    /// One-time pass over nights saved before the whole night's HRV was read. The
    /// scores follow in `rescore`.
    private func topUpOvernightHRV() async {
        guard isComplete, !defaults.bool(forKey: Self.hrvTopUpKey), !Task.isCancelled,
              await healthKitClient.authorizationState() == .authorized else { return }
        do {
            // Most of the stored year is older than the first of these readings.
            // None at all: an older watch, or no permission. Both can change, so look again next time.
            guard let first = try await healthKitClient.firstOvernightHRVDate() else { return }
            let nights = try await store.records(from: first, to: Date()).filter {
                $0.metrics[OvernightHRV.metricName] == nil && ($0.durationHours ?? 0) > 0
            }
            if !nights.isEmpty { defaults.set(false, forKey: Self.rescoreKey) }
            for night in nights {
                guard !Task.isCancelled else { return }
                guard let found = try await healthKitClient.fetchOvernightHRV(for: night.night) else { continue }
                try await store.update(key: night.key) { $0.metrics.merge(found.metrics) { $1 } }
                await Task.yield()
            }
        } catch { return }
        defaults.set(true, forKey: Self.hrvTopUpKey)
    }

    /// One-time pass that adds the evening heart rate and what the forecast learns from. Neither is part of a score.
    private func topUpEvenings() async {
        guard isComplete, !defaults.bool(forKey: Self.eveningTopUpKey), !Task.isCancelled,
              await healthKitClient.authorizationState() == .authorized else { return }
        do { try await EveningHistory.fill(store, client: healthKitClient) } catch { return }
        guard !Task.isCancelled else { return }
        defaults.set(true, forKey: Self.eveningTopUpKey)
        // The forecast on screen could not be made without these.
        await onRescored?()
    }

    /// One-time pass over nights saved before workout times were kept: notes when
    /// the last workout of the day before ended.
    private func topUpWorkouts() async {
        guard isComplete, !defaults.bool(forKey: Self.workoutTopUpKey),
              await healthKitClient.authorizationState() == .authorized else { return }
        let nights = (try? await store.records(from: .distantPast, to: Date())) ?? []
        if let first = nights.first?.night, let start = Calendar.current.date(byAdding: .day, value: -1, to: first) {
            let workouts: [DateInterval]
            do { workouts = try await healthKitClient.fetchWorkoutTimes(from: start, to: Date()) } catch { return }
            for (key, end) in Self.lastWorkoutEnds(workouts) {
                guard !Task.isCancelled else { return }
                try? await store.update(key: key) {
                    $0.metrics[NightSummary.workoutEndKey] = $0.workoutEnd ?? $0.hoursFromMidnight(end)
                }
            }
        }
        defaults.set(true, forKey: Self.workoutTopUpKey)
    }

    /// The last workout end of each day, under the key of the night that follows.
    /// Like a day's other activity, a workout running past midnight isn't counted.
    nonisolated static func lastWorkoutEnds(_ workouts: [DateInterval], calendar: Calendar = .current) -> [String: Date] {
        workouts.reduce(into: [:]) { ends, workout in
            guard calendar.isDate(workout.start, inSameDayAs: workout.end),
                  let night = calendar.date(byAdding: .day, value: 1, to: workout.end) else { return }
            let key = DayKey.string(for: night, calendar: calendar)
            ends[key] = max(ends[key] ?? workout.end, workout.end)
        }
    }

    /// One-time pass for installs that predate wake-time tracking: fills the
    /// wake time into recent nights that lack it. Reads sleep samples only.
    private func topUpWakeTimes() async {
        guard isComplete, !defaults.bool(forKey: Self.wakeTopUpKey),
              await healthKitClient.authorizationState() == .authorized,
              let start = Calendar.current.date(byAdding: .day, value: -Self.wakeTopUpNights, to: Date())
        else { return }
        let nights = (try? await store.records(from: start, to: Date())) ?? []
        for night in nights where WakeTiming.wakeMinute(night) == nil {
            guard !Task.isCancelled else { return }
            let found: Double?
            do { found = try await healthKitClient.fetchWakeTime(for: night.night) } catch { return }
            guard let wake = found else { continue }
            try? await store.update(key: night.key) { $0.metrics[WakeTiming.metricName] = wake }
            await Task.yield()
        }
        defaults.set(true, forKey: Self.wakeTopUpKey)
    }

    /// Wipes the store and starts over. Triggered from Settings.
    func rebuild() async {
        task?.cancel()
        await task?.value   // or its last write could land after the wipe
        // The user's own drink answers aren't in HealthKit; carry them across.
        let answered = ((try? await store.records(from: .distantPast, to: Date())) ?? []).filter { $0.alcoholFlag != nil }
        try? await store.deleteAll()
        try? await store.upsert(answered.map(\.answerOnly), shareScores: false)
        task = nil
        // Everything from here on is written with its median already.
        defaults.set(true, forKey: Self.medianTopUpKey)
        defaults.removeObject(forKey: Self.medianCursorKey)
        startOver()
    }

    // MARK: - Work

    private func run() async {
        guard await healthKitClient.authorizationState() == .authorized else { return }

        var offset = defaults.integer(forKey: Self.cursorKey)
        var emptyRun = 0
        var written = (try? await store.count()) ?? 0
        state = .running(done: offset, estimatedTotal: Self.maxNights)
        // Starting from nothing, every night is written with its median already.
        if offset == 0, written == 0 { defaults.set(true, forKey: Self.medianTopUpKey) }

        while offset < Self.maxNights, emptyRun < Self.emptyRunLimit, !Task.isCancelled {
            let batchEnd = min(offset + Self.batchSize, Self.maxNights)
            for o in offset..<batchEnd {
                guard let night = Calendar.current.date(byAdding: .day, value: -o, to: Date()) else { continue }
                // Already scored by the dashboard (or a previous run) — keep it.
                if let existing = try? await store.record(for: night), existing.score > 0 {
                    emptyRun = 0
                    continue
                }
                let fetched: NightSummary?
                do {
                    fetched = try await fetchNight(night)
                } catch {
                    // HealthKit can't be read while the phone is locked. That is
                    // not an empty night: stop here and resume from the cursor.
                    state = .idle
                    return
                }
                if let summary = fetched {
                    try? await store.upsert(summary, shareScores: false)
                    written += 1
                    emptyRun = 0
                } else {
                    emptyRun += 1
                    if emptyRun >= Self.emptyRunLimit { break }
                }
            }
            offset = batchEnd
            defaults.set(offset, forKey: Self.cursorKey)
            state = .running(done: offset, estimatedTotal: Self.maxNights)
            await Task.yield()
        }

        guard !Task.isCancelled else { return }
        // `rescore` adds these again, with every night in.
        try? await StressHistory.clear(store)
        try? await HRVSteadiness.clear(store)
        defaults.set(true, forKey: Self.completeKey)
        state = .complete(nights: written)
        await store.scheduleSharedScores()
    }

    /// Builds one night. Returns nil when HealthKit has no sleep for that date.
    /// Its score has no personal baseline yet; `rescore` adds that at the end.
    func fetchNight(_ night: Date) async throws -> NightSummary? {
        let indicators = try await healthKitClient.fetchSleepIndicators(for: night)
        guard indicators.contains(where: { $0.name == "Sleep Duration" && $0.value > 0 })
        else { return nil }

        let prevDay = Calendar.current.date(byAdding: .day, value: -1, to: night) ?? night
        async let activity = healthKitClient.fetchActivitySnapshot(for: prevDay)
        async let signals  = (try? healthKitClient.fetchSignals(for: night)) ?? []
        let summary = scoreEngine.score(indicators: indicators, weights: .default)
        return NightSummary.make(
            night: night,
            indicators: indicators,
            summary: summary,
            activity: await activity,
            signals: await signals
        )
    }
}

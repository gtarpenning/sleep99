import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class DashboardViewModel {
    var selectedDate: Date
    var indicators: [SleepIndicator]
    var summary: SleepScoreSummary
    var isSyncing: Bool
    var authorizationState: HealthAuthorizationState
    var lastNightStages: [SleepStageSample]
    var lastNightHeartRateSeries: SleepChartSeries?
    var lastNightHRVSeries: SleepChartSeries?
    var lastNightRespiratoryRateSeries: SleepChartSeries?
    var activitySnapshot: DailyActivitySnapshot?
    /// The 30 nights before the selected one, oldest first. Everything on the
    /// Sleep tab that says "usual" is worked out from these.
    var pastNights: [NightSummary] = []
    /// The value of each metric that earns full points for the selected night.
    private(set) var targets: [String: Double] = [:]
    /// How long the heart ran fast in the selected night, once there is a usual to compare with.
    private(set) var stress: SleepStress?
    var sleepDebt: SleepDebtSummary?
    /// The selected night's wake read against the inferred alarm; nil when no
    /// regular alarm shows up in recent wake times.
    var wakeTiming: WakeTiming.Result?
    /// What the selected night looks like to the drinks check, unless the user said there were none.
    private(set) var alcoholVerdict = AlcoholHeuristic.Verdict.none
    /// Set when several signals were off at once in the selected night.
    private(set) var offNight: OffNight?
    /// The evening before the selected night, and what earlier hot evenings led to.
    private(set) var evening: EveningHeart?
    private(set) var eveningOutlook: EveningOutlook?
    /// What was forecast for the selected night and the ones before it.
    private(set) var forecastRecord = ForecastRecord.empty
    /// The coming night, in the evening while the phone shows today.
    private(set) var tonight: TonightForecast?
    /// The evening leading up to it, so far.
    private(set) var tonightEvening: EveningHeart?
    /// When the user means to be asleep; kept, since iOS may close the app before then.
    var chosenBedtime: Date? = UserDefaults.standard.object(forKey: chosenBedtimeKey) as? Date {
        didSet { UserDefaults.standard.set(chosenBedtime, forKey: Self.chosenBedtimeKey) }
    }
    /// Goes up whenever a night is written to the store, so other tabs can follow.
    private(set) var savedNights = 0

    /// The selected night as the Sleep tab shows it.
    var home: HomeNight {
        HomeNight(date: selectedDate, summary: summary, indicators: indicators, targets: targets, past: pastNights,
                  activity: activitySnapshot, asleep: sleepInterval)
    }

    /// Asks what happened, when something did.
    var callout: NightCallout? {
        let isSurprise = forecast?.isSurprisinglyHigh == true
        guard alcoholVerdict == .likely || offNight != nil || isSurprise else { return nil }
        let night = home
        return NightCallout(verdict: alcoholVerdict, offNight: offNight, isSurprise: isSurprise, readings: night.sleep.readings + night.recovery.readings)
    }

    /// What was forecast for the selected night, next to what it turned out to be.
    var forecast: HeartForecast? { forecastRecord.forecast(for: selectedDate.startOfDay) }

    /// The start and end of the selected night's HRV, from watches that record it all night.
    var hrvHalves: HRVHalves? { HRVHalves(values: metricValues, past: pastNights) }

    /// The selected night's HRV, of the kind the Sleep tab shows.
    var shownHRV: Double? { HRVMeasure.value(in: metricValues, past: pastNights) }

    /// The lines to lay over the night's stages, each with the average the rest of the app shows.
    func nightLines(in interval: DateInterval) -> [NightLine] {
        let hrv = lastNightHRVSeries?.title == SleepSignalType.overnightHRV.displayName ? HRVMeasure.overnight : HRVMeasure.spotChecks
        return [
            NightLine(.heartRate, series: lastNightHeartRateSeries, in: interval, average: metricValues[HomeMetric.medianHR.rawValue]),
            NightLine(.hrv, series: lastNightHRVSeries, in: interval, average: metricValues[hrv]),
            NightLine(.breathing, series: lastNightRespiratoryRateSeries, in: interval, average: metricValues[HomeMetric.breathing.rawValue]),
        ].compactMap(\.self)
    }

    private var metricValues: [String: Double] {
        Dictionary(indicators.map { ($0.name, $0.value) }, uniquingKeysWith: { first, _ in first })
    }

    /// The day whose activity goes with the selected night.
    var dayBeforeTitle: String {
        Calendar.current.isDateInToday(selectedDate) ? "Yesterday" : "The day before"
    }

    /// Moves to a nearby night, but never into the future.
    func shiftDay(by days: Int) {
        guard let date = Calendar.current.date(byAdding: .day, value: days, to: selectedDate),
              date.startOfDay <= Date() else { return }   // by day: the time of day may be later than now
        selectedDate = date
        Task { await load() }
    }

    /// Sleep window for the selected night, derived from stage data.
    var sleepInterval: DateInterval? {
        let asleep = lastNightStages.filter { $0.stage != .inBed && $0.stage != .awake }
        guard let start = asleep.map(\.startDate).min(),
              let end   = asleep.map(\.endDate).max() else { return nil }
        return DateInterval(start: start, end: end)
    }

    /// Time in bed around the night, if something recorded it. Records that begin
    /// long before sleep aren't about going to bed.
    var inBedInterval: DateInterval? {
        guard let asleep = sleepInterval else { return nil }
        let records = lastNightStages.filter {
            $0.stage == .inBed && $0.endDate > asleep.start && $0.startDate < asleep.end
                && asleep.start.timeIntervalSince($0.startDate) < 3 * 3600
        }
        guard let start = records.map(\.startDate).min(), let end = records.map(\.endDate).max() else { return nil }
        return DateInterval(start: min(start, asleep.start), end: max(end, asleep.end))
    }

    private let healthKitClient: HealthKitClient
    private let scoreEngine: SleepScoreEngine
    private let localStore: SleepLocalStore
    private let authService: AuthService
    private let cloudKitService: CloudKitService
    /// The day that counted as today when data was last loaded.
    private var currentDay = Date().startOfDay
    let nightStore: NightRecordStore
    var tagStore: SleepTagStore?
    /// Set by the container; kicks off the one-time history import once authorized.
    var backfill: HistoryBackfill? {
        didSet {
            backfill?.onRescored = { [weak self] in
                await self?.loadPastNights()
                self?.recalculateScore()
            }
        }
    }

    init(
        healthKitClient: HealthKitClient,
        scoreEngine: SleepScoreEngine,
        localStore: SleepLocalStore,
        authService: AuthService,
        cloudKitService: CloudKitService,
        nightStore: NightRecordStore
    ) {
        self.healthKitClient = healthKitClient
        self.scoreEngine = scoreEngine
        self.localStore = localStore
        self.nightStore = nightStore
        self.authService = authService
        self.cloudKitService = cloudKitService
        let today = Date()
        self.selectedDate = today
        self.indicators = []
        self.summary = SleepScoreSummary(
            date: today,
            score: 0,
            trend: 0,
            sleepScore: 0,
            recoveryScore: 0,
            confidence: 0,
            primarySource: .appleHealth
        )
        self.isSyncing = false
        self.authorizationState = .needsPermission
        self.lastNightStages = []
        self.lastNightHeartRateSeries = nil
        self.lastNightHRVSeries = nil
        self.lastNightRespiratoryRateSeries = nil
        self.activitySnapshot = nil

        Task { @MainActor in
            await load()
            await prefetchWeek()
        }
    }

    // MARK: - Load (cache-first, auto-fetches if missing)

    /// The selected day can change during any `await` here (day swipes start a
    /// new load without waiting for this one), so every step works on the day it
    /// started with and stops once that day is no longer on screen.
    func load() async {
        let date = selectedDate
        authorizationState = await healthKitClient.authorizationState()
        guard authorizationState == .authorized else {
            resetDashboardData()
            return
        }

        await healthKitClient.requestNewAccessIfNeeded()
        backfill?.startIfNeeded()
        Task { await backfill?.resumeIfMoreIsShared() }

        let stored = await localStore.loadIndicators(for: date)
        guard isSelected(date) else { return }
        if !stored.isEmpty {
            indicators = stored
            // Load all supporting data before touching the score.
            await refreshLastNightData()
            await loadPastNights()
            guard isSelected(date) else { return }

            // If live stages show the cached night is out of date, refetch and show
            // only that single corrected score. Otherwise score once from cache.
            // Either way the score is set exactly ONCE — no A→B flicker.
            if shouldRefreshCachedIndicators() {
                await refreshFromHealthKit()
            } else {
                recalculateScore()
            }
        } else {
            // No cache — fetch from HealthKit (also handles past nights + score inside).
            await refreshFromHealthKit()
        }
    }

    /// Call when the app comes back to the foreground. iOS can keep it in memory
    /// for days, so "today" moves on by itself, and last night may only have
    /// synced from the watch since the last look.
    func refreshAfterBackground() async {
        let today = Date().startOfDay
        let isNewDay = today != currentDay
        if isNewDay, isSelected(currentDay) { selectedDate = Date() }
        currentDay = today
        await load()
        if isNewDay { await prefetchWeek() }
    }

    private func isSelected(_ date: Date) -> Bool {
        Calendar.current.isDate(date, inSameDayAs: selectedDate)
    }

    // MARK: - HealthKit fetch for selected date

    func refreshFromHealthKit() async {
        let date = selectedDate
        isSyncing = true
        defer { isSyncing = false }

        var fetched: [SleepIndicator] = []
        do {
            if authorizationState != .authorized {
                try await healthKitClient.requestAuthorization()
                authorizationState = await healthKitClient.authorizationState()
            }
            guard authorizationState == .authorized else {
                resetDashboardData()
                return
            }
            fetched = try await healthKitClient.fetchSleepIndicators(for: date)
            if !fetched.isEmpty { await localStore.saveIndicators(fetched, for: date) }
        } catch {
            authorizationState = await healthKitClient.authorizationState()
            guard authorizationState == .authorized else {
                resetDashboardData()
                return
            }
            fetched = await localStore.loadIndicators(for: date)
        }
        // The score needs the past nights to compare with, and the heart rate for stress.
        // This is the single place the score is set in this path.
        guard isSelected(date) else { return }
        await refreshLastNightData()
        await loadPastNights()
        guard isSelected(date) else { return }
        // Also when empty: a day without sleep must not keep the last day's numbers.
        indicators = fetched
        applyScore()
        finishScoring()
    }

    func requestHealthAccess() async {
        do {
            try await healthKitClient.requestAuthorization()
        } catch {}
        authorizationState = await healthKitClient.authorizationState()
        if authorizationState == .authorized {
            await refreshFromHealthKit()
            await prefetchWeek()
        } else {
            resetDashboardData()
        }
    }

    func recalculateScore() {
        guard authorizationState == .authorized else { return }
        applyScore()
        finishScoring()
    }

    private func applyScore() {
        stress = SleepStress(heartRate: lastNightHeartRateSeries?.points ?? [], usual: SleepStress.usualHeartRate(pastNights))
        indicators.removeAll { $0.name == NightSummary.stressKey }
        if let stress {
            indicators.append(SleepIndicator(name: NightSummary.stressKey, detail: "Heart rate well above usual", value: stress.minutes,
                                             unit: "min", category: .recovery, source: .appleWatch))
        }
        indicators.removeAll { $0.name == HRVSteadiness.metricName }
        let night = NightSummary.make(night: selectedDate, indicators: indicators, summary: nil, activity: nil)
        if night.metrics[OvernightHRV.metricName] != nil,
           let steadiness = HRVSteadiness.value(on: night.night, in: pastNights + [night]) {
            indicators.append(SleepIndicator(name: HRVSteadiness.metricName, detail: "Spread over seven nights", value: steadiness,
                                             unit: "%", category: .recovery, source: .appleWatch))
        }
        offNight = OffNight(values: night.metrics, past: pastNights)
        summary = scoreEngine.score(indicators: indicators, weights: .default, monthlyAverages: targets, past: pastNights)
    }

    /// Stores the score just applied and refreshes everything derived from it.
    /// Runs after the night's stages and signals are loaded, since the night
    /// record and the widget carry them.
    private func finishScoring() {
        let summary = summary
        let indicators = indicators
        let date = selectedDate
        let hasSleep = Self.hasSleep(indicators)
        // Family and the Home Screen show last night, whichever day is being browsed.
        let isLastNight = hasSleep && Calendar.current.isDateInToday(date)
        let widget = isLastNight ? widgetSnapshot(summary: summary, indicators: indicators) : nil
        Task { @MainActor in
            if hasSleep {
                await localStore.saveScore(
                    summary.score,
                    sleepScore: summary.sleepScore,
                    recoveryScore: summary.recoveryScore,
                    for: date
                )
                await upsertNightRecord(indicators: indicators, summary: summary, date: date)
                savedNights += 1
            }
            if let widget { WidgetSnapshotStore.save(widget) }
            await evaluateAlcohol()
            await loadSleepDebt()
            await loadWakeTiming()
            await loadEvening()
            if isLastNight { await publishToCloudKit(summary, indicators: indicators) }
        }
    }

    static func hasSleep(_ indicators: [SleepIndicator]) -> Bool {
        indicators.contains { $0.name == "Sleep Duration" && $0.value > 0 }
    }

    private func widgetSnapshot(summary: SleepScoreSummary, indicators: [SleepIndicator]) -> WidgetSnapshot {
        let window = WidgetSnapshotStore.chartWindow(heartRate: lastNightHeartRateSeries, stages: lastNightStages)
        func line(_ series: SleepChartSeries?) -> [WidgetLinePoint] {
            window.map { WidgetSnapshotStore.linePoints(from: series, window: $0) } ?? []
        }
        return WidgetSnapshot(
            updatedAt: Date(),
            score: summary.score,
            sleepScore: summary.sleepScore,
            recoveryScore: summary.recoveryScore,
            totalSleepMinutes: indicators.first(where: { $0.name == "Sleep Duration" }).map { DurationText.minutes($0.value) } ?? 0,
            stages: window.map { WidgetSnapshotStore.stageSpans(from: lastNightStages, window: $0) } ?? [],
            hr: line(lastNightHeartRateSeries),
            hrv: line(lastNightHRVSeries),
            rr: line(lastNightRespiratoryRateSeries)
        )
    }

    // MARK: - Private

    /// Silently fetches and caches the previous 30 days for usual ranges and week navigation.
    /// Already-cached days are skipped, so subsequent launches are fast.
    private func prefetchWeek() async {
        guard authorizationState == .authorized else { return }
        let hadBaseline = !pastNights.isEmpty
        let today = Date()
        for offset in 1..<30 {
            guard let day = Calendar.current.date(byAdding: .day, value: -offset, to: today) else { continue }
            let cached = await localStore.loadIndicators(for: day)
            if cached.isEmpty {
                if let fetched = try? await healthKitClient.fetchSleepIndicators(for: day), !fetched.isEmpty {
                    await localStore.saveIndicators(fetched, for: day)
                    // Keep a score the user has already seen; this one has no baseline.
                    let daySummary = await storedScore(for: day)
                        ?? scoreEngine.score(indicators: fetched, weights: .default)
                    await localStore.saveScore(
                        daySummary.score,
                        sleepScore: daySummary.sleepScore,
                        recoveryScore: daySummary.recoveryScore,
                        for: day
                    )
                    await upsertNightRecord(indicators: fetched, summary: daySummary, date: day)
                }
            }
            if await localStore.loadActivitySnapshot(for: day) == nil {
                let snap = await healthKitClient.fetchActivitySnapshot(for: day)
                await localStore.saveActivitySnapshot(snap, for: day)
            }
        }
        await importLegacyCacheIfNeeded()
        if backfill?.isComplete == true,
           let start = Calendar.current.date(byAdding: .day, value: -NightBaseline.nights, to: today.startOfDay) {
            try? await StressHistory.fill(nightStore, from: start, client: healthKitClient)
            try? await HRVSteadiness.fill(nightStore)
            try? await EveningHistory.fill(nightStore, from: start, client: healthKitClient)
        }
        await ScoreHistory.refresh(nightStore, engine: scoreEngine)
        // First run: last night was scored before there was any history to compare with.
        if hadBaseline { await loadPastNights() } else { await reloadBaselines() }
    }

    private func storedScore(for day: Date) async -> SleepScoreSummary? {
        guard let record = try? await nightStore.record(for: day), record.score > 0 else { return nil }
        return SleepScoreSummary(date: day, score: record.score, trend: 0,
                                 sleepScore: record.sleepScore, recoveryScore: record.recoveryScore,
                                 confidence: 0, primarySource: .appleHealth)
    }

    private func publishToCloudKit(_ summary: SleepScoreSummary, indicators: [SleepIndicator]) async {
        guard
            authService.isSignedIn,
            let userID = authService.userID,
            let displayName = authService.displayName
        else { return }
        // Sleep Duration is in hours; convert to minutes for the family feed display.
        let totalMinutes = indicators
            .first(where: { $0.name == "Sleep Duration" })
            .map { DurationText.minutes($0.value) } ?? 0
        let avgHR  = indicators.first(where: { $0.name == "Overnight Heart Rate" }).map { Int($0.value.rounded()) }
        let avgHRV = shownHRV.map { Int($0.rounded()) }
        do {
            try await cloudKitService.publishTodayScore(
                summary,
                totalMinutes: totalMinutes,
                userID: userID,
                displayName: displayName,
                avatarColor: "#5E5CE6",
                avatarEmoji: authService.avatarEmoji,
                avgHR: avgHR,
                avgHRV: avgHRV
            )
        } catch {}
    }

    private func refreshLastNightData() async {
        guard authorizationState == .authorized else {
            lastNightStages = []
            lastNightHeartRateSeries = nil
            lastNightHRVSeries = nil
            lastNightRespiratoryRateSeries = nil
            return
        }

        let date = selectedDate
        do {
            let activityDate = Calendar.current.date(byAdding: .day, value: -1, to: date) ?? date
            async let stagesTask    = healthKitClient.fetchSleepStages(for: date)
            async let signalsTask   = healthKitClient.fetchSignals(for: date)
            async let activityTask  = healthKitClient.fetchActivitySnapshot(for: activityDate)
            let (stages, signals, activity) = try await (stagesTask, signalsTask, activityTask)
            await localStore.saveActivitySnapshot(activity, for: activityDate)
            guard isSelected(date) else { return }

            // Find the PRIMARY sleep block — the longest contiguous run of asleep stages.
            // Using min/max of all asleep records breaks when third-party apps write wide
            // inBed records or when there are isolated outlier samples outside the main block.
            if let window = primarySleepWindow(from: stages) {
                lastNightStages = stages.filter { $0.startDate < window.end && $0.endDate > window.start }
                let clipped = signals.filter { $0.date >= window.start && $0.date <= window.end }
                lastNightHeartRateSeries       = makeSignalSeries(from: clipped, type: .heartRate)
                // The whole night if the watch recorded it, else the few spot checks.
                let overnight = makeSignalSeries(from: clipped, type: .overnightHRV)
                lastNightHRVSeries = (overnight?.points.count ?? 0) >= OvernightHRV.minimumReadings
                    ? overnight : makeSignalSeries(from: clipped, type: .heartRateVariability)
                lastNightRespiratoryRateSeries = makeSignalSeries(from: clipped, type: .respiratoryRate)
            } else {
                // No sleep logged; daytime readings aren't "last night".
                lastNightStages = []
                lastNightHeartRateSeries = nil
                lastNightHRVSeries = nil
                lastNightRespiratoryRateSeries = nil
            }
            activitySnapshot = activity
        } catch {
            guard isSelected(date) else { return }
            lastNightStages = []
            lastNightHeartRateSeries = nil
            lastNightHRVSeries = nil
            lastNightRespiratoryRateSeries = nil
        }
    }

    /// Finds the longest contiguous block of asleep stages (ignoring inBed/awake).
    /// Tolerates gaps up to 45 min between segments (brief awakenings, stage transitions).
    /// Returns nil only if there are no asleep stages at all.
    private func primarySleepWindow(from stages: [SleepStageSample]) -> DateInterval? {
        let asleep = stages
            .filter { $0.stage != .inBed && $0.stage != .awake }
            .sorted { $0.startDate < $1.startDate }
        guard !asleep.isEmpty else { return nil }

        let gapTolerance: TimeInterval = 45 * 60

        // Build contiguous blocks
        var blocks: [DateInterval] = []
        var blockStart = asleep[0].startDate
        var blockEnd   = asleep[0].endDate

        for stage in asleep.dropFirst() {
            if stage.startDate.timeIntervalSince(blockEnd) <= gapTolerance {
                blockEnd = max(blockEnd, stage.endDate)
            } else {
                blocks.append(DateInterval(start: blockStart, end: blockEnd))
                blockStart = stage.startDate
                blockEnd   = stage.endDate
            }
        }
        blocks.append(DateInterval(start: blockStart, end: blockEnd))

        // Return the longest block (most likely the main sleep session)
        return blocks.max(by: { $0.duration < $1.duration })
    }

    private func makeSignalSeries(from signals: [SleepSignalSample], type: SleepSignalType) -> SleepChartSeries? {
        let filtered = signals.filter { $0.name == type.rawValue }
        guard let unit = filtered.first?.unit, !filtered.isEmpty else { return nil }
        let points = filtered
            .map { SleepChartPoint(date: $0.date, value: $0.value) }
            .sorted { $0.date < $1.date }
        return SleepChartSeries(title: type.displayName, unit: unit, points: points)
    }

    private func shouldRefreshCachedIndicators() -> Bool {
        let stageHours = Self.asleepHours(in: lastNightStages)
        guard stageHours > 0 else { return false }
        let cachedHours = indicators.first(where: { $0.name == "Sleep Duration" })?.value ?? 0
        // Both come from the same samples, so any real gap means the watch
        // synced more of the night after it was cached.
        if abs(stageHours - cachedHours) >= 5.0 / 60 { return true }
        // Cached before the whole night's HRV was read, or before it had synced.
        if let hrv = lastNightHRVSeries, hrv.title == SleepSignalType.overnightHRV.displayName,
           !indicators.contains(where: { $0.name == OvernightHRV.metricName }) { return true }
        // Heart rate can arrive later than the stages do.
        return lastNightHeartRateSeries != nil && !indicators.contains { $0.name == "Overnight Heart Rate" }
    }

    /// Time asleep, counting stretches that two sources both logged once.
    static func asleepHours(in stages: [SleepStageSample]) -> Double {
        var seconds: TimeInterval = 0
        var countedUntil = Date.distantPast
        for stage in stages.sorted(by: { $0.startDate < $1.startDate })
        where stage.stage != .inBed && stage.stage != .awake && stage.endDate > countedUntil {
            seconds += stage.endDate.timeIntervalSince(max(stage.startDate, countedUntil))
            countedUntil = stage.endDate
        }
        return seconds / 3600
    }

    private func resetDashboardData() {
        indicators = []
        summary = SleepScoreSummary(
            date: selectedDate,
            score: 0,
            trend: 0,
            sleepScore: 0,
            recoveryScore: 0,
            confidence: 0,
            primarySource: .appleHealth
        )
        lastNightStages = []
        lastNightHeartRateSeries = nil
        lastNightHRVSeries = nil
        lastNightRespiratoryRateSeries = nil
        activitySnapshot = nil
        pastNights = []
        targets = [:]
        stress = nil
        offNight = nil
        alcoholVerdict = .none
        wakeTiming = nil
        evening = nil
        eveningOutlook = nil
        forecastRecord = .empty
        tonight = nil
        tonightEvening = nil
    }

    // MARK: - Alcohol heuristic

    nonisolated static let drinksTagName = "Drinks"
    private nonisolated static let chosenBedtimeKey = "tonight.bedtime"

    private func evaluateAlcohol() async {
        let cal = Calendar.current
        let selected = cal.startOfDay(for: selectedDate)
        guard let historyStart = cal.date(byAdding: .day, value: -60, to: selected),
              let historyEnd = cal.date(byAdding: .day, value: -1, to: selected) else { return }
        let hrvKey = HRVMeasure.key(for: metricValues, past: pastNights)
        let night = AlcoholHeuristic.night(from: indicators, hrvKey: hrvKey)
        let history = (try? await nightStore.records(from: historyStart, to: historyEnd)) ?? []
        let stored = try? await nightStore.record(for: selected)
        guard isSelected(selected) else { return }
        guard let night, stored?.alcoholFlag != false,
              let baseline = AlcoholHeuristic.baseline(from: history, hrvKey: hrvKey) else { alcoholVerdict = .none; return }
        alcoholVerdict = AlcoholHeuristic.evaluate(night: night, baseline: baseline).verdict
    }

    /// Tags the selected night with what the user says was going on, or takes the tag off again.
    func toggleCause(_ name: String) {
        guard let tagStore else { return }
        let isOn = tagStore.toggle(named: name, for: selectedDate)
        if name == Self.drinksTagName { recordDrinks(isOn) }
    }

    /// "Nothing I know of": stops asking about the selected night.
    func dismissCallout() {
        tagStore?.markUnexplained(selectedDate)
        recordDrinks(false)
    }

    /// Kept with the night, so the drinks check compares with nights without any.
    private func recordDrinks(_ drank: Bool) {
        let key = NightSummary.key(for: selectedDate.startOfDay)
        Task { try? await nightStore.update(key: key) { $0.alcoholFlag = drank } }
    }

    // MARK: - Night record plumbing

    /// Writes the selected night into the long-range store. Activity is the
    /// previous day's, signals give max HR, stages give the sleep window.
    private func upsertNightRecord(indicators: [SleepIndicator], summary: SleepScoreSummary, date: Date) async {
        let prevDay = Calendar.current.date(byAdding: .day, value: -1, to: date) ?? date
        var activity = await localStore.loadActivitySnapshot(for: prevDay)
        if activity == nil {
            let fetched = await healthKitClient.fetchActivitySnapshot(for: prevDay)
            await localStore.saveActivitySnapshot(fetched, for: prevDay)
            activity = fetched
        }
        let isSelected = isSelected(date)
        var record = NightSummary.make(
            night: date,
            indicators: indicators,
            summary: summary,
            activity: activity,
            signals: [],
            sleepInterval: isSelected ? sleepIntervalIfCurrent(for: date) : nil
        )
        // Loaded signals only describe this night if they end on its morning.
        if isSelected, let hr = lastNightHeartRateSeries,
           let last = hr.points.last?.date, Calendar.current.isDate(last, inSameDayAs: date) {
            record.maxHR = hr.points.map(\.value).max()
        }
        if let existing = try? await nightStore.record(for: date) { record.fillMissing(from: existing) }
        try? await nightStore.upsert(record)
    }

    /// The loaded stages' sleep window, but only if it ends on `date`. Stages
    /// are refreshed separately from indicators, so right after a date change
    /// they can still describe the previously selected night.
    private func sleepIntervalIfCurrent(for date: Date) -> DateInterval? {
        guard let interval = sleepInterval, Calendar.current.isDate(interval.end, inSameDayAs: date) else { return nil }
        return interval
    }

    /// Wake time for the selected night, read against the alarm inferred from
    /// the four weeks before it.
    private func loadWakeTiming() async {
        let cal = Calendar.current
        let selected = cal.startOfDay(for: selectedDate)
        guard let start = cal.date(byAdding: .day, value: -WakeTiming.lookbackDays, to: selected) else { return }
        let history = (try? await nightStore.records(from: start, to: selected)) ?? []
        guard cal.isDate(selected, inSameDayAs: selectedDate) else { return }
        var night = history.last(where: { cal.isDate($0.night, inSameDayAs: selected) })
            ?? NightSummary.make(night: selected, indicators: indicators, summary: summary, activity: nil)
        if night.sleepEnd == nil { night.sleepEnd = sleepIntervalIfCurrent(for: selected)?.end }
        wakeTiming = WakeTiming.evaluate(night: night, history: history)
    }

    private func loadEvening() async {
        let night = selectedDate.startOfDay
        let heart = try? await healthKitClient.wakingHeart(for: night, through: night)
        let (found, known) = await Task.detached(priority: .userInitiated) {
            (heart?.evening(before: night), heart.map { EveningHistory.metrics($0, before: night) } ?? [:])
        }.value
        if !known.isEmpty { try? await nightStore.update(key: DayKey.string(for: night)) { $0.metrics.merge(known) { $1 } } }
        let stored = (try? await nightStore.latest(ForecastRecord.history, endingAt: night)) ?? []
        // Without knowing when the watch changed, a forecast could be off by what the two read differently.
        let watchStarts = try? await healthKitClient.watchStarts()
        let (outlook, record) = await Task.detached(priority: .userInitiated) {
            (EveningOutlook(past: Array(stored.filter { $0.night < night }.suffix(EveningOutlook.nights + NightBaseline.nights))),
             watchStarts.map { ForecastRecord(nights: stored, watchStarts: $0) } ?? .empty)
        }.value
        guard isSelected(night) else { return }
        evening = found
        eveningOutlook = outlook
        forecastRecord = record
        await loadTonight(nights: stored, watchStarts: watchStarts)
    }

    /// The coming night from what is known until now; nothing while an older one is on screen.
    private func loadTonight(nights: [NightSummary], watchStarts: [Date]?) async {
        let now = Date(), night = TonightForecast.night(after: now)
        guard Calendar.current.isDateInToday(selectedDate), let watchStarts,
              let heart = try? await healthKitClient.wakingHeart(for: night, through: night) else {
            (tonight, tonightEvening) = (nil, nil)
            return
        }
        let found = await Task.detached(priority: .userInitiated) {
            (TonightForecast(night: night, heart: heart, nights: nights, watchStarts: watchStarts, now: now),
             heart.evening(before: night, now: now))
        }.value
        guard Calendar.current.isDateInToday(selectedDate) else { return }
        (tonight, tonightEvening) = found
    }

    /// One-time import of the UserDefaults cache so existing installs have
    /// their 30 days of stats immediately, before the HealthKit backfill lands.
    private func importLegacyCacheIfNeeded() async {
        let key = "nightStore.legacyImportDone"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        let cal = Calendar.current
        let today = Date()
        for offset in 0..<60 {
            guard let day = cal.date(byAdding: .day, value: -offset, to: today) else { continue }
            if let existing = try? await nightStore.record(for: day), existing.score > 0 { continue }
            let indicators = await localStore.loadIndicators(for: day)
            guard !indicators.isEmpty else { continue }
            let scores = await localStore.loadScores(from: day, to: day)
            let daySummary = scores.first.map {
                SleepScoreSummary(date: day, score: $0.score, trend: 0,
                                  sleepScore: $0.sleepScore ?? 0, recoveryScore: $0.recoveryScore ?? 0,
                                  confidence: 0, primarySource: .appleHealth)
            } ?? scoreEngine.score(indicators: indicators, weights: .default)
            await upsertNightRecord(indicators: indicators, summary: daySummary, date: day)
        }
        UserDefaults.standard.set(true, forKey: key)
    }

    /// Baselines come from the 30 nights before the *selected* one. Measuring an
    /// old night against today's baseline would change its score on every visit.
    private func loadPastNights() async {
        let date = selectedDate
        let stored = (try? await nightStore.latest(NightBaseline.nights + 1, endingAt: date)) ?? []
        guard isSelected(date) else { return }
        let nights = NightBaseline.past(of: date, in: stored)
        // Nothing stored yet for last night (first launch): keep what is there.
        if nights.isEmpty, Calendar.current.isDateInToday(date) { return }
        pastNights = nights
        targets = NightBaseline.targets(NightBaseline.stats(of: nights), weekdayOnly: ScoringBaselineSetting.weekdayOnly)
    }

    /// Called when the scoring-baseline setting changes.
    func reloadBaselines() async {
        await loadPastNights()
        recalculateScore()
        await ScoreHistory.refresh(nightStore, engine: scoreEngine)
        await loadPastNights()
    }

    private func loadSleepDebt() async {
        let date = selectedDate
        let debt = await sleepDebt(nights: SleepDebt.windowNights)
        guard isSelected(date) else { return }
        sleepDebt = debt
    }

    /// Debt after the *selected* night, counted from `count` nights back.
    /// Need comes from the best-rested fortnight in the last 90 nights.
    func sleepDebt(nights count: Int) async -> SleepDebtSummary? {
        let cal = Calendar.current
        let selected = cal.startOfDay(for: selectedDate)
        guard let historyStart = cal.date(byAdding: .day, value: -90, to: selected) else { return nil }
        // The selected night may not be persisted yet on first load; synthesise it.
        let unsaved = Self.hasSleep(indicators)
            ? NightSummary.make(night: selected, indicators: indicators, summary: summary, activity: nil) : nil
        var nights = (try? await nightStore.records(from: historyStart, to: selected)) ?? []
        if let unsaved, nights.last?.key != unsaved.key { nights.append(unsaved) }
        let history = nights.map(SleepDebtNight.init)
        guard !history.isEmpty else { return nil }
        let deepRem = history.compactMap(\.deepRemMinutes)
        return SleepDebt.compute(
            nights: history,
            need: SleepDebt.baselineNeed(from: history),
            baselineDeepRem: deepRem.isEmpty ? nil : deepRem.reduce(0, +) / Double(deepRem.count),
            window: count
        )
    }
}

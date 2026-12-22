#if DEBUG
import Foundation

/// Intentionally messy fake sleep data for previews and on-device mock mode.
/// It includes overlaps, out-of-order entries, and off-window noise to stress session selection logic.
enum MockSleepData {

    // MARK: - Reference night: 11:00 PM → 7:15 AM (435 min session, ~420 min asleep)

    private static let bedtime: Date = {
        var c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        c.hour = 23; c.minute = 0; c.second = 0
        return Calendar.current.date(from: c)!.addingTimeInterval(-86400) // last night
    }()

    private static func t(_ minutesFromBed: Double) -> Date {
        bedtime.addingTimeInterval(minutesFromBed * 60)
    }

    // MARK: - Sleep stages
    // Main session is still around 11:00 PM → 7:15 AM, but data is intentionally messy:
    // - broad inBed records from third-party apps
    // - overlapping and duplicated asleep segments
    // - out-of-order rows
    // - a short post-wake nap in the same day

    static let stages: [SleepStageSample] = [
        // Third-party broad inBed records
        .init(stage: .inBed,      startDate: t(-840), endDate: t(435)),
        .init(stage: .inBed,      startDate: t(-75),  endDate: t(6)),

        .init(stage: .inBed,      startDate: t(0),   endDate: t(18)),   // latency 18 min
        .init(stage: .asleepCore, startDate: t(18),  endDate: t(45)),   // 27 min
        .init(stage: .asleepDeep, startDate: t(45),  endDate: t(95)),   // 50 min
        .init(stage: .asleepCore, startDate: t(90),  endDate: t(121)),  // overlap/dup stream
        .init(stage: .asleepCore, startDate: t(95),  endDate: t(120)),  // 25 min
        .init(stage: .asleepREM,  startDate: t(120), endDate: t(150)),  // 30 min
        .init(stage: .awake,      startDate: t(150), endDate: t(158)),  // 8 min
        .init(stage: .asleepCore, startDate: t(158), endDate: t(195)),  // 37 min
        .init(stage: .asleepDeep, startDate: t(195), endDate: t(230)),  // 35 min
        .init(stage: .asleepCore, startDate: t(230), endDate: t(265)),  // 35 min
        .init(stage: .asleepREM,  startDate: t(265), endDate: t(310)),  // 45 min
        .init(stage: .asleepCore, startDate: t(310), endDate: t(340)),  // 30 min
        .init(stage: .asleepREM,  startDate: t(340), endDate: t(380)),  // 40 min
        .init(stage: .awake,      startDate: t(271), endDate: t(273)),  // micro-awake
        .init(stage: .awake,      startDate: t(380), endDate: t(383)),  // 3 min
        .init(stage: .asleepCore, startDate: t(383), endDate: t(420)),  // 37 min (rounds core to ~191)
        .init(stage: .inBed,      startDate: t(420), endDate: t(435)),

        // Out-of-order: short pre-sleep nap in evening.
        .init(stage: .asleepCore, startDate: t(-240), endDate: t(-205)),
        .init(stage: .awake,      startDate: t(-205), endDate: t(-198)),

        // Post-wake nap that can contaminate broad windows.
        .init(stage: .asleepREM,  startDate: t(725), endDate: t(755)),
    ]

    // MARK: - Heart rate signal (bpm, ~5-min intervals)
    // Includes realistic overnight signal plus intentional noisy duplicates/outliers.

    static let heartRateSeries: SleepChartSeries = {
        let rawValues: [(Double, Double)] = [
            (18,58),(25,56),(35,54),(50,50),(65,47),(80,45),(95,44),
            (108,46),(122,50),(135,55),(150,60),(158,56),(165,52),
            (180,48),(200,45),(215,43),(230,46),(245,50),(265,56),
            (280,60),(300,63),(320,58),(340,62),(360,65),(380,68),
            (383,59),(395,55),(410,53),(420,56),(435,58)
        ]
        let points = rawValues.map { SleepChartPoint(date: t($0.0), value: $0.1) }
        return SleepChartSeries(title: "Heart Rate", unit: "bpm", points: points)
    }()
    // Avg ≈ 54 bpm, Min ≈ 43 bpm  (lowest at t≈215, which is 215-18=197 min into sleep out of 402 → fraction ≈ 0.49)

    // MARK: - HRV signal (ms)

    static let hrvSeries: SleepChartSeries = {
        let rawValues: [(Double, Double)] = [
            (18,38),(30,42),(50,48),(70,55),(90,58),(110,52),(130,46),
            (150,40),(165,50),(185,56),(205,61),(225,59),(245,52),
            (265,46),(285,52),(305,48),(325,52),(345,50),(365,44),
            (383,46),(400,50),(415,48),(435,44)
        ]
        let points = rawValues.map { SleepChartPoint(date: t($0.0), value: $0.1) }
        return SleepChartSeries(title: "HRV", unit: "ms", points: points)
    }()
    // Avg ≈ 50 ms

    // MARK: - Respiratory rate signal (br/min)

    static let rrSeries: SleepChartSeries = {
        let rawValues: [(Double, Double)] = [
            (18,15),(30,14),(50,13),(70,13),(90,12),(110,13),(130,14),
            (150,15),(165,13),(185,12),(205,12),
            (215,13),(220,14),(225,14),(232,13),
            (245,14),
            (265,15),(285,14),(305,13),(325,14),(345,15),(365,16),
            (383,14),(400,13),(415,14),(435,15)
        ]
        let points = rawValues.map { SleepChartPoint(date: t($0.0), value: $0.1) }
        return SleepChartSeries(title: "Respiratory Rate", unit: "br/min", points: points)
    }()
    // Avg ≈ 14 br/min

    // MARK: - SleepSignalSamples (for HealthKitClient mock)

    static let signals: [SleepSignalSample] = {
        var out: [SleepSignalSample] = []

        // Daytime / off-session HR.
        let nonSleepHR: [(Double, Double)] = [
            (-840,78),(-780,82),(-720,75),(-660,88),(-600,72),(-540,95),
            (-480,85),(-420,79),(-360,71),(-300,74),(-240,80),(-180,77),
            (-120,73),(-60,70),(-30,65),
            (455,70),(500,84),(545,96),(590,109),(635,82),(680,76),(730,121)
        ]
        for (min, bpm) in nonSleepHR {
            out.append(SleepSignalSample(name: SleepSignalType.heartRate.rawValue,
                                         value: bpm, unit: "bpm", date: t(min), source: .appleWatch))
        }

        // Sleep HR/HRV/RR
        for p in heartRateSeries.points {
            out.append(SleepSignalSample(name: SleepSignalType.heartRate.rawValue,
                                         value: p.value, unit: "bpm", date: p.date, source: .appleWatch))
        }
        // Duplicate/competing sensor points at the same timestamps.
        for p in [(65.0, 62.0), (215.0, 59.0), (340.0, 66.0)] {
            out.append(SleepSignalSample(
                name: SleepSignalType.heartRate.rawValue,
                value: p.1,
                unit: "bpm",
                date: t(p.0),
                source: .appleWatch
            ))
        }
        for p in hrvSeries.points {
            out.append(SleepSignalSample(name: SleepSignalType.heartRateVariability.rawValue,
                                         value: p.value, unit: "ms", date: p.date, source: .appleWatch))
        }
        // A few off-session HRV records that should be excluded by tight windows.
        for p in [(560.0, 26.0), (620.0, 31.0)] {
            out.append(SleepSignalSample(
                name: SleepSignalType.heartRateVariability.rawValue,
                value: p.1,
                unit: "ms",
                date: t(p.0),
                source: .appleWatch
            ))
        }
        for p in rrSeries.points {
            out.append(SleepSignalSample(name: SleepSignalType.respiratoryRate.rawValue,
                                         value: p.value, unit: "br/min", date: p.date, source: .appleWatch))
        }
        out.append(SleepSignalSample(
            name: SleepSignalType.respiratoryRate.rawValue,
            value: 20,
            unit: "br/min",
            date: t(610),
            source: .appleWatch
        ))
        return out
    }()

    // MARK: - Indicators
    // Matches MetricRegistry exactly (all scored metrics + weight-0 tracked metrics).
    // These are kept stable for UI scoring previews and are intentionally not tied to messy stage/signal fixtures.

    static let indicators: [SleepIndicator] = [

        // ── Sleep Architecture ─────────────────────────────────────────────────
        SleepIndicator(name: "Sleep Duration",
                       detail: "Total time asleep",
                       value: 6.52,            // 391 min ÷ 60
                       unit: "hr", category: .sleepArchitecture, source: .appleWatch,
                       range: 4...8),

        SleepIndicator(name: "Sleep Efficiency",
                       detail: "Time asleep vs time in bed",
                       value: 93,              // 391 ÷ 420 × 100
                       unit: "%", category: .sleepArchitecture, source: .appleWatch,
                       range: 70...98),

        SleepIndicator(name: "Sleep Latency",
                       detail: "Minutes to fall asleep",
                       value: 18,              // 18-min inBed before first asleep
                       unit: "min", category: .sleepArchitecture, source: .appleWatch,
                       range: 0...45),

        SleepIndicator(name: "REM Sleep",
                       detail: "Absolute REM minutes",
                       value: 115,             // 30+45+40 min
                       unit: "min", category: .sleepArchitecture, source: .appleWatch,
                       range: 30...120),

        SleepIndicator(name: "Deep Sleep",
                       detail: "Absolute deep sleep minutes",
                       value: 85,              // 50+35 min
                       unit: "min", category: .sleepArchitecture, source: .appleWatch,
                       range: 10...90),

        SleepIndicator(name: "Core Sleep",
                       detail: "Absolute core sleep minutes",
                       value: 191,             // 27+25+37+35+30+37 min
                       unit: "min", category: .sleepArchitecture, source: .appleWatch,
                       range: 60...240),

        SleepIndicator(name: "Bedtime Consistency",
                       detail: "Time you fell asleep",
                       value: 11.0,            // 11 PM = 11.0 hours from noon
                       unit: "bedtime", category: .sleepArchitecture, source: .appleHealth,
                       range: 8...14),

        SleepIndicator(name: "Long Awakenings",
                       detail: "Awake periods 10+ min · 0 = perfect",
                       value: 0,
                       unit: "x", category: .sleepArchitecture, source: .appleHealth,
                       range: 0...3),

        // ── Recovery ──────────────────────────────────────────────────────────
        SleepIndicator(name: "Lowest Overnight HR",
                       detail: "Minimum HR during sleep",
                       value: 43,              // min from HR signal
                       unit: "bpm", category: .recovery, source: .appleWatch,
                       range: 40...70),

        SleepIndicator(name: "Overnight Heart Rate",
                       detail: "Median HR during sleep",
                       value: 54,              // from HR signal (weight-0, tracked only)
                       unit: "bpm", category: .recovery, source: .appleWatch,
                       range: 45...75),

        SleepIndicator(name: "Time to Lowest HR",
                       detail: "Lower is better · 0 = right away, 1 = never",
                       value: 0.49,            // lowest at ~t215, 197 min into 402 min sleep
                       unit: "fraction", category: .recovery, source: .appleWatch,
                       range: 0...1),

        SleepIndicator(name: "HRV",
                       detail: "Heart rate variability (SDNN)",
                       value: 50,              // avg from HRV signal
                       unit: "ms", category: .recovery, source: .appleWatch,
                       range: 20...90),

        SleepIndicator(name: "Respiratory Rate",
                       detail: "Average breaths per minute",
                       value: 14,              // avg from RR signal
                       unit: "br/min", category: .recovery, source: .appleWatch,
                       range: 10...20),

        SleepIndicator(name: "Blood Oxygen",
                       detail: "Average SpO2",
                       value: 97,
                       unit: "%", category: .recovery, source: .appleWatch,
                       range: 90...100),

        // Derived the same way HealthKitClient does, from the HR and HRV above.
        SleepIndicator(name: "Sleep Stress",
                       detail: "Composite of overnight HR + HRV · lower is better",
                       value: SleepStress.compute(hr: 54, hrv: 50) ?? 0,
                       unit: "score", category: .recovery, source: .appleWatch,
                       range: 0...100),
    ]

    // MARK: - Monthly stats (30-day personal baselines)
    // Realistic averages — gives the detail sheet rich data to display.

    static let monthlyStats: [String: MetricStats] = [
        "Sleep Duration":       .init(avg: 7.0,  min: 5.2,  max: 8.6,  count: 28),
        "Bedtime Consistency":  .init(avg: 11.0, min: 9.5,  max: 13.5, count: 28),
        "Long Awakenings":      .init(avg: 0.5,  min: 0,    max: 3,    count: 28),
        "Sleep Efficiency":     .init(avg: 88,   min: 74,   max: 97,   count: 28),
        "Sleep Latency":        .init(avg: 15,   min: 4,    max: 44,   count: 26),
        "REM Sleep":            .init(avg: 108,  min: 68,   max: 145,  count: 28),
        "Deep Sleep":           .init(avg: 78,   min: 42,   max: 112,  count: 28),
        "Core Sleep":           .init(avg: 183,  min: 130,  max: 235,  count: 28),
        "Overnight Heart Rate": .init(avg: 55,   min: 49,   max: 63,   count: 27),
        "Lowest Overnight HR":  .init(avg: 46,   min: 40,   max: 55,   count: 27),
        "Time to Lowest HR":    .init(avg: 0.32, min: 0.10, max: 0.62, count: 27),
        "HRV":                  .init(avg: 48,   min: 30,   max: 70,   count: 27),
        "Respiratory Rate":     .init(avg: 13.8, min: 11.5, max: 16.5, count: 27),
        "Blood Oxygen":         .init(avg: 97.2, min: 95.5, max: 99.0, count: 25),
    ]

    // MARK: - Activity snapshot (yesterday's activity day)

    static let activitySnapshot: DailyActivitySnapshot = {
        let now = Date()
        let dayStart = Calendar.current.startOfDay(for: now).addingTimeInterval(-86400)
        return DailyActivitySnapshot(
            date: dayStart,
            steps: 8_420,
            activeCalories: 538,
            exerciseMinutes: 52,
            standMinutes: 490,
            floorsClimbed: 14,
            peakHR: 158,
            vo2Max: 48.2,
            workouts: [
                WorkoutSummary(
                    id: UUID(uuidString: "11111111-0000-0000-0000-000000000001")!,
                    activityName: "Running",
                    durationMinutes: 34,
                    activeCalories: 385,
                    startDate: dayStart.addingTimeInterval(7 * 3600),
                    endDate:   dayStart.addingTimeInterval(7 * 3600 + 34 * 60)
                ),
                WorkoutSummary(
                    id: UUID(uuidString: "11111111-0000-0000-0000-000000000002")!,
                    activityName: "Yoga",
                    durationMinutes: 22,
                    activeCalories: 92,
                    startDate: dayStart.addingTimeInterval(18 * 3600),
                    endDate:   dayStart.addingTimeInterval(18 * 3600 + 22 * 60)
                ),
            ]
        )
    }()

    // MARK: - Tag correlations (mock — simulates 60 nights of history)

    static let tagCorrelations: [TagCorrelation] = {
        let alcoholTag = SleepTag(id: UUID(uuidString: "AAAAAAAA-0000-0000-0000-000000000001")!, name: "alcohol")
        let stressTag  = SleepTag(id: UUID(uuidString: "AAAAAAAA-0000-0000-0000-000000000002")!, name: "stressed")
        let gymTag     = SleepTag(id: UUID(uuidString: "AAAAAAAA-0000-0000-0000-000000000003")!, name: "exercised")

        let alcoholCorrelation = TagCorrelation(
            tag: alcoholTag,
            taggedNights: 6,
            avgScoreTagged: 54,
            avgScoreBaseline: 78,
            metricImpacts: [
                MetricImpact(metricName: "HRV",              unit: "ms",     taggedAvg: 33,   baselineAvg: 50,   lowerIsBetter: false),
                MetricImpact(metricName: "Overnight Heart Rate", unit: "bpm", taggedAvg: 63,  baselineAvg: 54,   lowerIsBetter: true),
                MetricImpact(metricName: "REM Sleep",        unit: "min",    taggedAvg: 68,   baselineAvg: 108,  lowerIsBetter: false),
                MetricImpact(metricName: "Sleep Efficiency", unit: "%",      taggedAvg: 79,   baselineAvg: 88,   lowerIsBetter: false),
                MetricImpact(metricName: "Respiratory Rate", unit: "br/min", taggedAvg: 15.8, baselineAvg: 13.8, lowerIsBetter: true),
            ],
            nextDayImpacts: [
                MetricImpact(metricName: "Exercise",         unit: "min",    taggedAvg: 14,    baselineAvg: 38,    lowerIsBetter: false),
                MetricImpact(metricName: "Steps",            unit: "steps",  taggedAvg: 5_900, baselineAvg: 8_300, lowerIsBetter: false),
            ]
        )

        let stressCorrelation = TagCorrelation(
            tag: stressTag,
            taggedNights: 9,
            avgScoreTagged: 64,
            avgScoreBaseline: 78,
            metricImpacts: [
                MetricImpact(metricName: "Sleep Latency",    unit: "min",    taggedAvg: 34,   baselineAvg: 15,   lowerIsBetter: true),
                MetricImpact(metricName: "Deep Sleep",       unit: "min",    taggedAvg: 51,   baselineAvg: 78,   lowerIsBetter: false),
                MetricImpact(metricName: "HRV",              unit: "ms",     taggedAvg: 41,   baselineAvg: 50,   lowerIsBetter: false),
                MetricImpact(metricName: "Long Awakenings",  unit: "x",      taggedAvg: 1.6,  baselineAvg: 0.4,  lowerIsBetter: true),
            ]
        )

        let gymCorrelation = TagCorrelation(
            tag: gymTag,
            taggedNights: 14,
            avgScoreTagged: 84,
            avgScoreBaseline: 78,
            metricImpacts: [
                MetricImpact(metricName: "Deep Sleep",       unit: "min",    taggedAvg: 98,   baselineAvg: 78,   lowerIsBetter: false),
                MetricImpact(metricName: "HRV",              unit: "ms",     taggedAvg: 57,   baselineAvg: 50,   lowerIsBetter: false),
                MetricImpact(metricName: "Lowest Overnight HR", unit: "bpm", taggedAvg: 41,   baselineAvg: 46,   lowerIsBetter: true),
            ]
        )

        return [alcoholCorrelation, stressCorrelation, gymCorrelation]
    }()

    // MARK: - Activity monthly stats (30-day ranges for each activity metric)

    static let activityMonthlyStats: [String: MetricStats] = [
        "steps":  .init(avg: 7_650, min: 2_800, max: 14_200, count: 28),
        "kcal":   .init(avg: 485,   min: 180,   max: 820,    count: 28),
        "ex":     .init(avg: 36,    min: 0,     max: 92,     count: 28),
        "peakhr": .init(avg: 155,   min: 118,   max: 196,    count: 26),
        "floors": .init(avg: 9,     min: 2,     max: 22,     count: 28),
        "stand":  .init(avg: 440,   min: 210,   max: 660,    count: 27),
        "vo2":    .init(avg: 47.4,  min: 43.0,  max: 52.1,   count: 12),
    ]

    // MARK: - Summary

    static let summary = SleepScoreSummary(
        date: Date(),
        score: 78,
        trend: 3,
        sleepScore: 76,
        recoveryScore: 81,
        confidence: 0.9,
        primarySource: .appleWatch
    )

    // MARK: - Score history (last 30 days)

    static let scoreHistory: [SleepScoreTrendPoint] = {
        // Realistic 30-day arc: rough patch → gradual improvement → current
        let scores: [(Double, Double, Double)] = [
            (58, 55, 61), (61, 58, 63), (54, 51, 57), (67, 64, 70), (63, 60, 65),
            (70, 67, 72), (72, 69, 74), (65, 63, 68), (68, 65, 70), (74, 71, 76),
            (71, 68, 73), (76, 73, 78), (69, 67, 72), (73, 70, 75), (78, 76, 80),
            (75, 72, 77), (80, 77, 82), (72, 70, 74), (77, 74, 79), (74, 72, 77),
            (62, 58, 65), (71, 68, 73), (68, 70, 66),
            (75, 72, 77), (73, 76, 71), (79, 77, 81),
            (76, 74, 78), (81, 79, 83), (80, 78, 82), (78, 76, 81),
        ]
        return scores.enumerated().map { i, trio in
            let date = Calendar.current.date(byAdding: .day, value: -(29 - i), to: Date().startOfDay)!
            return SleepScoreTrendPoint(date: date, score: trio.0, sleepScore: trio.1, recoveryScore: trio.2)
        }
    }()

    // MARK: - Night history (long-range store)

    /// Deterministic, plausible history: weekends sleep later and worse, a slow
    /// fitness trend (VO₂ up, sleeping HR down), and a few "drinks" nights with
    /// HR +20 %. Newest night is yesterday.
    static func nightSummaries(count: Int) -> [NightSummary] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var rng = SeededRandom(seed: 42)
        // Separate streams so later additions don't shift the rest of the mock history.
        var wakeRng = SeededRandom(seed: 7)
        var flightsRng = SeededRandom(seed: 11)
        return (1...count).compactMap { offset -> NightSummary? in
            guard let night = cal.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let weekend = DayType.classify(wakeDate: night) == .weekend
            let fitness = Double(count - offset) / Double(count)          // 0 → 1 over history
            let drinks = weekend && rng.next() < 0.45
            let hours = (weekend ? 6.4 : 7.3) + rng.gaussian() * 0.6 + (drinks ? -0.5 : 0)
            let hr = (58 - 5 * fitness) * (drinks ? 1.22 : 1.0) + rng.gaussian() * 2
            let hrv = (42 + 12 * fitness) * (drinks ? 0.7 : 1.0) + rng.gaussian() * 6
            let deep = Swift.max(20, (75 - (drinks ? 25 : 0)) + rng.gaussian() * 12)
            let rem = Swift.max(30, (105 - (drinks ? 30 : 0)) + rng.gaussian() * 15)
            let eff = Swift.min(98, Swift.max(70, 91 + rng.gaussian() * 4 - (drinks ? 5 : 0)))
            let score = Swift.min(97, Swift.max(30,
                42 + hours * 5 + (hrv - 40) * 0.4 - (hr - 55) * 0.8 + deep * 0.1 - (drinks ? 8 : 0) + rng.gaussian() * 4))
            let steps = weekend ? 6000 + rng.gaussian() * 2500 : 9000 + rng.gaussian() * 3000
            let exercise = Swift.max(0, (weekend ? 25 : 45) + rng.gaussian() * 25)
            let bedtime = (weekend ? 11.5 : 10.8) + rng.gaussian() * 0.5
            // Weekdays: a 6:45 alarm, beaten by 10–50 min about a third of the
            // time. Weekends: no alarm, wake times spread over the morning.
            let beatAlarm = wakeRng.next() < 0.35
            let wakeMinute = weekend
                ? 8 * 60 + wakeRng.gaussian() * 45
                : 6 * 60 + 45 + (beatAlarm ? -(10 + wakeRng.next() * 40) : wakeRng.next() * 3)
            var s = NightSummary(
                night: night,
                score: score.rounded(),
                sleepScore: Swift.min(99, score - 3 + rng.gaussian() * 3),
                recoveryScore: Swift.min(99, score + 3 + rng.gaussian() * 3),
                metrics: [
                    "Sleep Duration": Swift.max(3.5, hours),
                    "Sleep Efficiency": eff,
                    "Sleep Latency": Swift.max(2, 15 + rng.gaussian() * 8),
                    "REM Sleep": rem,
                    "Deep Sleep": deep,
                    "Core Sleep": Swift.max(60, hours * 60 - rem - deep),
                    "Overnight Heart Rate": hr,
                    "Lowest Overnight HR": hr - 8 + rng.gaussian(),
                    "HRV": Swift.max(12, hrv),
                    "Respiratory Rate": 14.2 + rng.gaussian() * 0.6,
                    "Bedtime Consistency": bedtime,
                    "REM Cycle Count": Double(Int(3 + rng.next() * 3)),
                    "Long Awakenings": Double(Int(rng.next() * 2.4)),
                ],
                maxHR: hr + 14 + rng.gaussian() * 3,
                steps: Swift.max(500, steps),
                activeCalories: Swift.max(100, 420 + rng.gaussian() * 150),
                exerciseMinutes: exercise,
                peakHR: 120 + exercise * 0.8 + rng.gaussian() * 8,
                vo2Max: 42 + 5 * fitness + rng.gaussian() * 0.4,
                sleepStart: cal.date(byAdding: .hour, value: -Int(24 - bedtime + 12), to: night),
                sleepEnd: cal.date(byAdding: .second, value: Int(wakeMinute * 60), to: night),
                dayType: weekend ? .weekend : .weekday,
                alcoholFlag: nil
            )
            s.metrics["Sleep Stress"] = Swift.max(0, Swift.min(100, 30 + (hr - 55) * 3 - (hrv - 40)))
            s.metrics[NightSummary.flightsKey] = Swift.max(0, (9 + flightsRng.gaussian() * 5).rounded())
            return s
        }
    }
}

/// Tiny deterministic PRNG so mock history is stable between launches.
struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 6364136223846793005 &+ 1442695040888963407 }
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }
    /// Approximate standard normal (Box–Muller).
    mutating func gaussian() -> Double {
        let u1 = Swift.max(next(), 1e-9), u2 = next()
        return (-2 * log(u1)).squareRoot() * cos(2 * .pi * u2)
    }
}
#endif

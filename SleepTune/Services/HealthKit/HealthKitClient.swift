import Foundation
import HealthKit
import Observation

private var HealthReadTypes: Set<HKObjectType> {
    var types: [HKObjectType] = []

    if let t = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .heartRate) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .restingHeartRate) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .walkingHeartRateAverage) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .respiratoryRate) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .oxygenSaturation) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .bodyTemperature) { types.append(t) }

    if #available(iOS 16.0, watchOS 9.0, *) {
        if let t = HKObjectType.quantityType(forIdentifier: .appleSleepingWristTemperature) { types.append(t) }
    }

    if let t = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .stepCount) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .flightsClimbed) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .appleExerciseTime) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .appleStandTime) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .basalEnergyBurned) { types.append(t) }

    if let t = HKObjectType.quantityType(forIdentifier: .vo2Max) { types.append(t) }
    if let t = HKObjectType.quantityType(forIdentifier: .environmentalAudioExposure) { types.append(t) }

    types.append(HKObjectType.workoutType())
    types += [HKCharacteristicType(.dateOfBirth), HKCharacteristicType(.biologicalSex),
              HKQuantityType(.distanceCycling), HKQuantityType(.runningPower), HKQuantityType(.cyclingPower)]
    if #available(iOS 27.0, *) { types.append(HKQuantityType(.heartRateVariabilityRMSSD)) }

    return Set(types)
}

@MainActor
@Observable
class HealthKitClient {
    private let healthStore = HKHealthStore()
    private let calendar = Calendar.current
    private var hasCheckedAccess = false
    private var knownWatchStarts: (read: Date, starts: [Date])?

    // HealthKit intentionally never exposes read permission status to apps.
    // authorizationStatus(for:) only reflects write/share access, which we
    // never request. We track whether the user has gone through the prompt
    // ourselves via UserDefaults.
    private static let authGrantedKey = "healthkit_auth_granted"

    func requestAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        try await healthStore.requestAuthorization(toShare: [], read: HealthReadTypes)
        // If we get here without throwing, the prompt was shown (user may have
        // allowed some or all types — HealthKit won't say which, and that's fine).
        UserDefaults.standard.set(true, forKey: Self.authGrantedKey)
    }

    /// Asks once per launch if this version reads something Health hasn't asked
    /// about yet. Its sheet lists only what is new.
    func requestNewAccessIfNeeded() async {
        guard !hasCheckedAccess, await authorizationState() == .authorized else { return }
        hasCheckedAccess = true
        let status = try? await healthStore.statusForAuthorizationRequest(toShare: [], read: HealthReadTypes)
        if status == .shouldRequest { try? await requestAuthorization() }
    }

    func authorizationState() async -> HealthAuthorizationState {
        guard HKHealthStore.isHealthDataAvailable() else { return .unavailable }
        let granted = UserDefaults.standard.bool(forKey: Self.authGrantedKey)
        return granted ? .authorized : .needsPermission
    }

    func fetchSignals(for date: Date) async throws -> [SleepSignalSample] {
        let sleepWindow = sleepInterval(for: date)
        let broadPredicate = HKQuery.predicateForSamples(
            withStart: sleepWindow.start,
            end: sleepWindow.end,
            options: [.strictStartDate, .strictEndDate]
        )

        // Narrow vitals to the actual sleep period (asleep samples only) so daytime
        // HR doesn't bleed into the "Last Night" chart.
        let sleepSamples: [HKCategorySample] = (try? await fetchSamples(
            type: HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
            predicate: broadPredicate,
            limit: HKObjectQueryNoLimit,
            sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
        )) ?? []
        let asleepValues: Set<Int32> = [
            Int32(HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue),
            Int32(HKCategoryValueSleepAnalysis.asleepREM.rawValue),
            Int32(HKCategoryValueSleepAnalysis.asleepCore.rawValue),
            Int32(HKCategoryValueSleepAnalysis.asleepDeep.rawValue),
        ]
        let asleepOnly = sleepSamples.filter { asleepValues.contains(Int32($0.value)) }
        // Use ONLY asleep samples for the HR window — inBed can start hours before actual sleep.
        // Fall back to broadPredicate only if there are literally no asleep records at all.
        let sleepStart = asleepOnly.map(\.startDate).min()
        let sleepEnd   = asleepOnly.map(\.endDate).max()

        let predicate: NSPredicate
        if let start = sleepStart, let end = sleepEnd {
            predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [.strictStartDate, .strictEndDate])
        } else {
            predicate = broadPredicate
        }

        let quantityTypes: [(HKQuantityTypeIdentifier, HKUnit, String)] = [
            (.heartRate, .count().unitDivided(by: .minute()), "bpm"),
            (.restingHeartRate, .count().unitDivided(by: .minute()), "bpm"),
            (.walkingHeartRateAverage, .count().unitDivided(by: .minute()), "bpm"),
            (.heartRateVariabilitySDNN, .secondUnit(with: .milli), "ms"),
            (.respiratoryRate, .count().unitDivided(by: .minute()), "br/min"),
            (.oxygenSaturation, .percent(), "%"),
            (.bodyTemperature, .degreeCelsius(), "°C"),
            (.appleSleepingWristTemperature, .degreeCelsius(), "°C")
        ]

        var signals: [SleepSignalSample] = []
        for (identifier, unit, label) in quantityTypes {
            guard let type = HKObjectType.quantityType(forIdentifier: identifier) else { continue }
            let samples: [HKQuantitySample] = try await fetchSamples(
                type: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            )
            let mapped = samples.map { sample in
                SleepSignalSample(
                    name: identifier.rawValue,
                    value: sample.quantity.doubleValue(for: unit),
                    unit: label,
                    date: sample.startDate,
                    source: .appleHealth
                )
            }
            signals.append(contentsOf: mapped)
        }
        // Asking for a kind the user hasn't been asked about yet is an error; the rest of the night still counts.
        signals += ((try? await fetchOvernightHRVReadings(predicate: predicate)) ?? []).map {
            SleepSignalSample(name: SleepSignalType.overnightHRV.rawValue, value: $0.value, unit: "ms", date: $0.date, source: .appleHealth)
        }

        return signals
    }

    func fetchSleepStages(for date: Date) async throws -> [SleepStageSample] {
        let sleepWindow = sleepInterval(for: date)
        let predicate = HKQuery.predicateForSamples(
            withStart: sleepWindow.start,
            end: sleepWindow.end,
            options: [.strictStartDate, .strictEndDate]
        )

        let samples: [HKCategorySample] = try await fetchSamples(
            type: HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
            predicate: predicate,
            limit: HKObjectQueryNoLimit,
            sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
        )

        return samples.compactMap { sample in
            guard let stage = sleepStage(from: sample.value) else { return nil }
            return SleepStageSample(
                stage: stage,
                startDate: sample.startDate,
                endDate: sample.endDate
            )
        }
    }

    /// Wake time (hours since midnight) of the primary sleep session, from
    /// sleep samples alone. Cheap enough to top up nights stored before wake
    /// time was tracked.
    func fetchWakeTime(for date: Date) async throws -> Double? {
        let sleepWindow = sleepInterval(for: date)
        let samples: [HKCategorySample] = try await fetchSamples(
            type: HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
            predicate: HKQuery.predicateForSamples(
                withStart: sleepWindow.start, end: sleepWindow.end, options: [.strictStartDate, .strictEndDate]
            ),
            limit: HKObjectQueryNoLimit,
            sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
        )
        return buildSleepIndicators(from: samples).first { $0.name == WakeTiming.metricName }?.value
    }

    /// Every heart rate reading of the primary sleep session, oldest first. Its
    /// median is what is stored as "Overnight Heart Rate".
    func fetchSleepingHeartRate(for date: Date) async throws -> [SleepChartPoint] {
        guard let window = try await primarySleep(for: date) else { return [] }
        return try await fetchHeartRateSamples(predicate: HKQuery.predicateForSamples(
            withStart: window.start, end: window.end, options: [.strictStartDate, .strictEndDate]
        )).map { SleepChartPoint(date: $0.date, value: $0.bpm) }
    }

    /// HRV of the whole night, if the watch took it.
    func fetchOvernightHRV(for date: Date) async throws -> OvernightHRV? {
        guard let window = try await primarySleep(for: date) else { return nil }
        return OvernightHRV(readings: try await fetchOvernightHRVReadings(predicate: HKQuery.predicateForSamples(
            withStart: window.start, end: window.end, options: [.strictStartDate, .strictEndDate]
        )), asleep: window)
    }

    /// When the first reading of the kind that `OvernightHRV` needs was taken.
    func firstOvernightHRVDate() async throws -> Date? {
        guard #available(iOS 27.0, *) else { return nil }
        let samples: [HKQuantitySample] = try await fetchSamples(
            type: HKQuantityType(.heartRateVariabilityRMSSD), predicate: HKQuery.predicateForSamples(withStart: nil, end: Date()), limit: 1,
            sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
        )
        return samples.first?.startDate
    }

    private func primarySleep(for date: Date) async throws -> DateInterval? {
        let sleepWindow = sleepInterval(for: date)
        let samples: [HKCategorySample] = try await fetchSamples(
            type: HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
            predicate: HKQuery.predicateForSamples(
                withStart: sleepWindow.start, end: sleepWindow.end, options: [.strictStartDate, .strictEndDate]
            ),
            limit: HKObjectQueryNoLimit,
            sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
        )
        return samples.isEmpty ? nil : asleepWindow(of: filteredToPrimarySession(samples))
    }

    /// Birthday and sex as set in Health; nil without a birthday, or without permission.
    func bodyProfile() -> BodyProfile? {
        guard let parts = try? healthStore.dateOfBirthComponents(), let birthday = calendar.date(from: parts) else { return nil }
        let sex: BiologicalSex? = switch try? healthStore.biologicalSex().biologicalSex {
        case .female: .female
        case .male: .male
        default: nil
        }
        return BodyProfile(birthday: birthday, sex: sex)
    }

    /// Resting heart rate of each day that has one, by `DayKey`.
    func restingHeartRates(from start: Date, to end: Date) async throws -> [String: Double] {
        let samples: [HKQuantitySample] = try await fetchSamples(
            type: HKQuantityType(.restingHeartRate), predicate: HKQuery.predicateForSamples(withStart: start, end: end),
            limit: HKObjectQueryNoLimit, sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
        )
        // The watch refines a day's value as it goes; the last one stands.
        return samples.reduce(into: [:]) {
            $0[DayKey.string(for: $1.startDate)] = $1.quantity.doubleValue(for: .count().unitDivided(by: .minute()))
        }
    }

    /// Runs and outdoor rides that were long enough to say something.
    func workoutOutputs(from start: Date, to end: Date) async throws -> [WorkoutOutput] {
        let kinds: [(WorkoutOutput.Sport, HKWorkoutActivityType, HKQuantityTypeIdentifier, HKQuantityTypeIdentifier)] = [
            (.run, .running, .distanceWalkingRunning, .runningPower), (.ride, .cycling, .distanceCycling, .cyclingPower),
        ]
        var outputs: [WorkoutOutput] = []
        for (sport, activity, distance, power) in kinds {
            let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
                HKQuery.predicateForWorkouts(with: activity), HKQuery.predicateForSamples(withStart: start, end: end),
            ])
            let workouts: [HKWorkout] = try await fetchSamples(
                type: .workoutType(), predicate: predicate, limit: HKObjectQueryNoLimit,
                sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            )
            outputs += workouts.compactMap { workout in
                // Indoors the watch only guesses the distance.
                guard workout.metadata?[HKMetadataKeyIndoorWorkout] as? Bool != true,
                      let meters = workout.statistics(for: HKQuantityType(distance))?.sumQuantity()?.doubleValue(for: .meter())
                else { return nil }
                return WorkoutOutput(
                    sport: sport, start: workout.startDate, minutes: workout.duration / 60, kilometers: meters / 1000,
                    averageHR: workout.statistics(for: HKQuantityType(.heartRate))?.averageQuantity()?
                        .doubleValue(for: .count().unitDivided(by: .minute())),
                    power: workout.statistics(for: HKQuantityType(power))?.averageQuantity()?.doubleValue(for: .watt())
                )
            }.filter(\.isComparable)
        }
        return outputs
    }

    /// When every workout in the span started and ended, oldest first.
    func fetchWorkoutTimes(from start: Date, to end: Date) async throws -> [DateInterval] {
        let workouts: [HKWorkout] = try await fetchSamples(
            type: HKObjectType.workoutType(),
            predicate: HKQuery.predicateForSamples(withStart: start, end: end, options: [.strictStartDate, .strictEndDate]),
            limit: HKObjectQueryNoLimit,
            sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
        )
        return workouts.map { DateInterval(start: $0.startDate, end: max($0.startDate, $0.endDate)) }
    }

    /// Heart rate and steps while awake, going back far enough before `first` to know what is usual.
    /// - Returns: Nil without any heart rate.
    func wakingHeart(for first: Date, through last: Date) async throws -> WakingHeart? {
        guard let start = calendar.date(byAdding: .day, value: -(WakingHeart.historyDays + 1), to: first.startOfDay),
              let end = calendar.date(byAdding: .hour, value: 14, to: last.startOfDay) else { return nil }
        let span = HKQuery.predicateForSamples(withStart: start, end: end)
        async let rates = statistics(of: .heartRate, options: .discreteAverage, matching: span, from: start)
        async let steps = statistics(of: .stepCount, options: .cumulativeSum, matching: span, from: start)
        async let workouts = fetchWorkoutTimes(from: start, to: end)
        async let watches = watchStarts(from: start, to: end)
        let asleep: [HKCategorySample] = try await fetchSamples(
            type: HKCategoryType(.sleepAnalysis),
            predicate: NSCompoundPredicate(andPredicateWithSubpredicates: [
                span, HKCategoryValueSleepAnalysis.predicateForSamples(equalTo: HKCategoryValueSleepAnalysis.allAsleepValues),
            ]),
            limit: HKObjectQueryNoLimit, sort: []
        )
        let heartRate = Dictionary(try await rates.map {
            ($0.startDate, $0.averageQuantity()?.doubleValue(for: .count().unitDivided(by: .minute())))
        }) { $1 }
        let stepCount = Dictionary(try await steps.map { ($0.startDate, $0.sumQuantity()?.doubleValue(for: .count()) ?? 0) }) { $1 }
        let slices = heartRate.compactMap { date, rate in
            rate.map { WakingSlice(start: date, heartRate: $0, stepsPerMinute: stepCount[date, default: 0] / (WakingSlice.length / 60)) }
        }
        guard !slices.isEmpty else { return nil }
        return WakingHeart(slices: slices, asleep: asleep.map { DateInterval(start: $0.startDate, end: max($0.startDate, $0.endDate)) },
                           workouts: try await workouts, watchStarts: try await watches)
    }

    /// When a different watch model was first worn in the last two years, oldest first. Reading that much takes a
    /// moment and rarely changes, so it is kept for an hour.
    func watchStarts() async throws -> [Date] {
        if let known = knownWatchStarts, known.read.timeIntervalSinceNow > -3600 { return known.starts }
        guard let start = calendar.date(byAdding: .year, value: -2, to: Date()) else { return [] }
        let starts = try await watchStarts(from: start, to: Date())
        knownWatchStarts = (Date(), starts)
        return starts
    }

    /// When a different watch model was first worn in the span, oldest first.
    private func watchStarts(from start: Date, to end: Date) async throws -> [Date] {
        var starts: [Date] = [], until = end, current: String?
        // Someone who changes watches every day gets the last few; those are all that matter.
        while starts.count < 5 {
            var parts = [HKQuery.predicateForSamples(withStart: start, end: until, options: .strictEndDate),
                         HKQuery.predicateForObjects(withDeviceProperty: HKDevicePropertyKeyModel, allowedValues: ["Watch"])]
            if let current {
                parts.append(NSCompoundPredicate(notPredicateWithSubpredicate: HKQuery.predicateForObjects(
                    withDeviceProperty: HKDevicePropertyKeyHardwareVersion, allowedValues: [current])))
            }
            let newest: [HKQuantitySample] = try await fetchSamples(
                type: HKQuantityType(.heartRate), predicate: NSCompoundPredicate(andPredicateWithSubpredicates: parts), limit: 1,
                sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]
            )
            guard let sample = newest.first, let model = sample.device?.hardwareVersion else { break }
            if current != nil { starts.append(sample.endDate) }
            (current, until) = (model, sample.endDate)
        }
        return starts.reversed()
    }

    /// One statistic for each `WakingSlice.length` that has readings.
    private func statistics(of type: HKQuantityTypeIdentifier, options: HKStatisticsOptions, matching predicate: NSPredicate,
                          from start: Date) async throws -> [HKStatistics] {
        try await HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(type), predicate: predicate), options: options,
            anchorDate: start, intervalComponents: DateComponents(second: Int(WakingSlice.length))
        ).result(for: healthStore).statistics()
    }

    /// How far back the app may read. Since iOS 27 people can share only their recent history.
    func historyLimit() async throws -> HistoryLimit {
        guard #available(iOS 27.0, *) else { return HistoryLimit(date: nil) }
        let types: Set<HKObjectType> = [HKCategoryType(.sleepAnalysis), HKQuantityType(.heartRate)]
        return HistoryLimit(date: try await healthStore.earliestAuthorizedSampleDate(for: types).values.max())
    }

    func fetchSleepIndicators(for date: Date) async throws -> [SleepIndicator] {
        let sleepWindow = sleepInterval(for: date)
        let sleepPredicate = HKQuery.predicateForSamples(
            withStart: sleepWindow.start,
            end: sleepWindow.end,
            options: [.strictStartDate, .strictEndDate]
        )
        let dayInterval = dayInterval(for: date)
        let dayPredicate = HKQuery.predicateForSamples(
            withStart: dayInterval.start,
            end: dayInterval.end,
            options: [.strictStartDate, .strictEndDate]
        )

        let sleepSamples: [HKCategorySample] = try await fetchSamples(
            type: HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
            predicate: sleepPredicate,
            limit: HKObjectQueryNoLimit,
            sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
        )

        // Nothing slept (or nothing synced yet): report no night rather than one
        // of zeros scored on daytime heart rate.
        guard sleepDurationHours(from: sleepSamples) > 0 else { return [] }

        var indicators: [SleepIndicator] = []
        indicators.append(contentsOf: buildSleepIndicators(from: sleepSamples))

        // Narrow to primary session first — same filter used by buildSleepIndicators —
        // so the window is the real night, not the full 32h query span.
        indicators.append(contentsOf: await buildRecoveryIndicators(
            predicate: sleepPredicate,
            sleepWindow: asleepWindow(of: filteredToPrimarySession(sleepSamples))
        ))
        indicators.append(contentsOf: await buildActivityIndicators(predicate: dayPredicate))
        indicators.append(contentsOf: await buildWorkoutIndicators(predicate: dayPredicate))

        return indicators
    }

    func fetchChartSeries(for date: Date, days: Int) async throws -> [SleepChartSeries] {
        let dayCount = max(days, 1)
        let dates = (0..<dayCount).compactMap { offset in
            calendar.date(byAdding: .day, value: -offset, to: date.startOfDay)
        }.sorted()

        var durationPoints: [SleepChartPoint] = []
        var hrvPoints: [SleepChartPoint] = []

        for day in dates {
            let window = sleepInterval(for: day)
            let predicate = HKQuery.predicateForSamples(
                withStart: window.start,
                end: window.end,
                options: [.strictStartDate, .strictEndDate]
            )

            let sleepSamples: [HKCategorySample] = try await fetchSamples(
                type: HKObjectType.categoryType(forIdentifier: .sleepAnalysis),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            )
            let hoursAsleep = sleepDurationHours(from: sleepSamples)
            durationPoints.append(SleepChartPoint(date: day, value: hoursAsleep))

            let hrvAverage = await fetchAverage(
                for: .heartRateVariabilitySDNN,
                predicate: predicate,
                unit: .secondUnit(with: .milli)
            ) ?? 0
            hrvPoints.append(SleepChartPoint(date: day, value: hrvAverage))
        }

        return [
            SleepChartSeries(title: "Sleep Duration", unit: "hr", points: durationPoints),
            SleepChartSeries(title: "HRV", unit: "ms", points: hrvPoints)
        ]
    }

    func fetchActivitySnapshot(for date: Date) async -> DailyActivitySnapshot {
        let interval = dayInterval(for: date)
        let predicate = HKQuery.predicateForSamples(
            withStart: interval.start,
            end: interval.end,
            options: [.strictStartDate, .strictEndDate]
        )

        async let steps         = fetchSum(for: .stepCount,           predicate: predicate, unit: .count())
        async let activeCal     = fetchSum(for: .activeEnergyBurned,  predicate: predicate, unit: .kilocalorie())
        async let exerciseMins  = fetchSum(for: .appleExerciseTime,   predicate: predicate, unit: .minute())
        async let standMins     = fetchSum(for: .appleStandTime,      predicate: predicate, unit: .minute())
        async let floors        = fetchSum(for: .flightsClimbed,      predicate: predicate, unit: .count())
        async let peakHR        = fetchMax(for: .heartRate,           predicate: predicate, unit: .count().unitDivided(by: .minute()))

        // VO2 Max changes slowly — fetch the most recent sample on or before end of this day
        let vo2MaxPredicate = HKQuery.predicateForSamples(
            withStart: interval.start.addingTimeInterval(-90 * 24 * 3600),
            end: interval.end,
            options: [.strictEndDate]
        )
        async let vo2Max = fetchLatest(for: .vo2Max, predicate: vo2MaxPredicate, unit: HKUnit(from: "ml/kg·min"))

        let rawWorkouts: [HKWorkout] = (try? await fetchSamples(
            type: HKObjectType.workoutType(),
            predicate: predicate,
            limit: HKObjectQueryNoLimit,
            sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
        )) ?? []

        let workouts = rawWorkouts.map { w in
            WorkoutSummary(
                id: w.uuid,
                activityName: w.workoutActivityType.displayName,
                durationMinutes: w.duration / 60,
                activeCalories: w.totalEnergyBurned?.doubleValue(for: .kilocalorie()),
                startDate: w.startDate,
                endDate: w.endDate
            )
        }

        return DailyActivitySnapshot(
            date: date,
            steps: await steps,
            activeCalories: await activeCal,
            exerciseMinutes: await exerciseMins,
            standMinutes: await standMins,
            floorsClimbed: await floors,
            peakHR: await peakHR,
            vo2Max: await vo2Max,
            workouts: workouts
        )
    }
}

extension HealthKitClient {
    fileprivate func sleepStage(from value: Int) -> SleepStage? {
        switch value {
        case HKCategoryValueSleepAnalysis.inBed.rawValue:
            return .inBed
        case HKCategoryValueSleepAnalysis.awake.rawValue:
            return .awake
        case HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue:
            return .asleep
        case HKCategoryValueSleepAnalysis.asleepCore.rawValue:
            return .asleepCore
        case HKCategoryValueSleepAnalysis.asleepDeep.rawValue:
            return .asleepDeep
        case HKCategoryValueSleepAnalysis.asleepREM.rawValue:
            return .asleepREM
        default:
            return nil
        }
    }

    func sleepInterval(for date: Date) -> DateInterval {
        let startOfDay = date.startOfDay
        // Start at 6pm the previous evening to catch early bedtimes.
        // End at 2pm the following afternoon to catch late risers.
        let start = calendar.date(byAdding: .hour, value: -18, to: startOfDay) ?? startOfDay
        let end   = calendar.date(byAdding: .hour, value: 14, to: startOfDay) ?? startOfDay.addingTimeInterval(14 * 3600)
        return DateInterval(start: start, end: end)
    }

    func dayInterval(for date: Date) -> DateInterval {
        let startOfDay = date.startOfDay
        let end = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay.addingTimeInterval(24 * 3600)
        return DateInterval(start: startOfDay, end: end)
    }

    /// Returns samples belonging only to the primary sleep session —
    /// the longest contiguous block of asleep samples with ≤45 min gaps.
    /// inBed and awake samples that overlap the chosen window are included.
    private func filteredToPrimarySession(_ samples: [HKCategorySample]) -> [HKCategorySample] {
        let asleepValues: Set<HKCategoryValueSleepAnalysis> = [
            .asleepUnspecified, .asleepREM, .asleepCore, .asleepDeep
        ]
        let asleep = samples
            .filter { asleepValues.contains(HKCategoryValueSleepAnalysis(rawValue: $0.value) ?? .inBed) }
            .sorted { $0.startDate < $1.startDate }

        guard !asleep.isEmpty else { return samples }

        let gapTolerance: TimeInterval = 45 * 60
        var blocks: [DateInterval] = []
        var blockStart = asleep[0].startDate
        var blockEnd   = asleep[0].endDate

        for sample in asleep.dropFirst() {
            if sample.startDate.timeIntervalSince(blockEnd) <= gapTolerance {
                blockEnd = max(blockEnd, sample.endDate)
            } else {
                blocks.append(DateInterval(start: blockStart, end: blockEnd))
                blockStart = sample.startDate
                blockEnd   = sample.endDate
            }
        }
        blocks.append(DateInterval(start: blockStart, end: blockEnd))

        guard let primary = blocks.max(by: { $0.duration < $1.duration }) else { return samples }

        // Keep all samples (including inBed/awake) that fall within the primary window.
        return samples.filter { $0.startDate < primary.end && $0.endDate > primary.start }
    }

    /// First to last asleep sample; the whole span when nothing is marked asleep.
    func asleepWindow(of samples: [HKCategorySample]) -> DateInterval? {
        let asleepValues = HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue)
        let asleep = samples.filter { asleepValues.contains($0.value) }
        let spanning = asleep.isEmpty ? samples : asleep
        guard let start = spanning.map(\.startDate).min(), let end = spanning.map(\.endDate).max() else { return nil }
        return DateInterval(start: start, end: end)
    }

    func fetchHeartRateSamples(predicate: NSPredicate) async throws -> [(date: Date, bpm: Double)] {
        let samples: [HKQuantitySample] = try await fetchSamples(
            type: HKObjectType.quantityType(forIdentifier: .heartRate),
            predicate: predicate,
            limit: HKObjectQueryNoLimit,
            sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
        )
        let unit = HKUnit.count().unitDivided(by: .minute())
        return samples.map { ($0.startDate, $0.quantity.doubleValue(for: unit)) }
    }

    /// RMSSD readings, oldest first; none before iOS 27.
    func fetchOvernightHRVReadings(predicate: NSPredicate) async throws -> [SleepChartPoint] {
        guard #available(iOS 27.0, *) else { return [] }
        let samples: [HKQuantitySample] = try await fetchSamples(
            type: HKQuantityType(.heartRateVariabilityRMSSD), predicate: predicate, limit: HKObjectQueryNoLimit,
            sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
        )
        return samples.map { SleepChartPoint(date: $0.startDate, value: $0.quantity.doubleValue(for: .secondUnit(with: .milli))) }
    }

    /// Value of the newest sample matching `predicate`.
    func fetchLatest(for identifier: HKQuantityTypeIdentifier, predicate: NSPredicate, unit: HKUnit) async -> Double? {
        let samples: [HKQuantitySample]? = try? await fetchSamples(
            type: HKObjectType.quantityType(forIdentifier: identifier),
            predicate: predicate,
            limit: 1,
            sort: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
        )
        return samples?.first?.quantity.doubleValue(for: unit)
    }

    func fetchSamples<T: HKSample>(
        type: HKSampleType?,
        predicate: NSPredicate,
        limit: Int,
        sort: [NSSortDescriptor]
    ) async throws -> [T] {
        guard let type else { return [] }
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: limit,
                sortDescriptors: sort
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: (samples as? [T]) ?? [])
            }
            healthStore.execute(query)
        }
    }

    func fetchStatistics(
        type: HKQuantityType?,
        predicate: NSPredicate,
        options: HKStatisticsOptions
    ) async throws -> HKStatistics? {
        guard let type else { return nil }
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: options
            ) { _, result, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: result)
            }
            healthStore.execute(query)
        }
    }

    func buildSleepIndicators(from allSamples: [HKCategorySample]) -> [SleepIndicator] {
        // Narrow to the primary sleep session (longest contiguous asleep block, 45-min gap tolerance).
        // This prevents summing two nights or a nap from the same 20-hour query window.
        let samples = filteredToPrimarySession(allSamples)

        let asleepSamples = samples.filter { sample in
            switch HKCategoryValueSleepAnalysis(rawValue: sample.value) {
            case .asleepUnspecified, .asleepREM, .asleepCore, .asleepDeep:
                return true
            case .inBed, .awake, .none:
                return false
            @unknown default:
                return false
            }
        }

        let inBedStart = samples
            .filter { HKCategoryValueSleepAnalysis(rawValue: $0.value) == .inBed }
            .map(\.startDate)
            .min()
        let asleepStart = asleepSamples.map(\.startDate).min()

        let sleepLatencyMinutes: Double? = {
            guard let inBedStart, let asleepStart else { return nil }
            let latency = asleepStart.timeIntervalSince(inBedStart) / 60
            return max(0, latency)
        }()

        let longAwakeningThreshold: TimeInterval = 10 * 60
        let awakeSamples = samples.filter { HKCategoryValueSleepAnalysis(rawValue: $0.value) == .awake }
        let longMiddleAwakeSamples = awakeSamples.filter { sample in
            let duration = sample.endDate.timeIntervalSince(sample.startDate)
            guard duration >= longAwakeningThreshold else { return false }
            let hasAsleepBefore = asleepSamples.contains { $0.endDate <= sample.startDate }
            let hasAsleepAfter = asleepSamples.contains { $0.startDate >= sample.endDate }
            guard hasAsleepBefore && hasAsleepAfter else { return false }
            // Only penalize awakenings in the first 8h of sleep.
            // Awakenings after 8h of accumulated sleep are not counted.
            let sleepBeforeAwakening = unionSleepSeconds(
                from: samples.filter { $0.endDate <= sample.startDate }
            ) { v in v == .asleepUnspecified || v == .asleepREM || v == .asleepCore || v == .asleepDeep }
            return sleepBeforeAwakening < 8 * 3600
        }

        // Use interval union to avoid double-counting when multiple sources (e.g. Oura + Apple Watch)
        // write overlapping asleep records for the same time period.
        let asleep = unionSleepSeconds(from: samples) { v in
            v == .asleepUnspecified || v == .asleepREM || v == .asleepCore || v == .asleepDeep
        }
        let rem  = unionSleepSeconds(from: samples) { $0 == .asleepREM }
        let deep = unionSleepSeconds(from: samples) { $0 == .asleepDeep }
        let core = unionSleepSeconds(from: samples) { $0 == .asleepCore }
        let inBed = unionSleepSeconds(from: samples) { $0 == .inBed }

        let hoursAsleep = asleep / 3600

        // Apple Watch never writes inBed samples — derive session span instead.
        // Session span = first sample start → last sample end (covers asleep + awake segments).
        let sessionInBed: TimeInterval = {
            if inBed > 0 { return inBed }
            let allStarts = samples.map(\.startDate)
            let allEnds   = samples.map(\.endDate)
            guard let earliest = allStarts.min(), let latest = allEnds.max() else { return 0 }
            return latest.timeIntervalSince(earliest)
        }()
        let hoursInBed = sessionInBed / 3600
        let efficiency = hoursInBed > 0 ? (hoursAsleep / hoursInBed) : 0
        let remMinutes  = rem  / 60
        let deepMinutes = deep / 60
        let coreMinutes = core / 60

        // Detect whether the source actually provided per-stage breakdown data.
        // Whoop and some 3rd-party apps only write `.asleepUnspecified`, in which case
        // REM/Deep/Core indicators would all be 0. Emit only the ones we actually have
        // — the score engine handles missing categories gracefully via its weight
        // normalisation, so omitting these doesn't crater the sleep score.
        let hasREM  = samples.contains { $0.value == HKCategoryValueSleepAnalysis.asleepREM.rawValue }
        let hasDeep = samples.contains { $0.value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue }
        let hasCore = samples.contains { $0.value == HKCategoryValueSleepAnalysis.asleepCore.rawValue }

        var indicators: [SleepIndicator] = [
            SleepIndicator(
                name: "Sleep Duration",
                detail: "Total time asleep",
                value: hoursAsleep,
                unit: "hr",
                category: .sleepArchitecture,
                source: .appleHealth,
                range: 4...8  // 8h = perfect score
            ),
            SleepIndicator(
                name: "Sleep Efficiency",
                detail: "Time asleep vs time in bed",
                value: efficiency * 100,
                unit: "%",
                category: .sleepArchitecture,
                source: .appleHealth,
                range: 70...98
            ),
        ]

        if hasREM {
            indicators.append(SleepIndicator(
                name: "REM Sleep",
                detail: "Absolute REM minutes",
                value: remMinutes,
                unit: "min",
                category: .sleepArchitecture,
                source: .appleHealth,
                range: 30...120
            ))
        }
        if hasDeep {
            indicators.append(SleepIndicator(
                name: "Deep Sleep",
                detail: "Absolute deep sleep minutes",
                value: deepMinutes,
                unit: "min",
                category: .sleepArchitecture,
                source: .appleHealth,
                range: 10...90
            ))
        }
        if hasCore {
            indicators.append(SleepIndicator(
                name: "Core Sleep",
                detail: "Absolute core sleep minutes",
                value: coreMinutes,
                unit: "min",
                category: .sleepArchitecture,
                source: .appleHealth,
                range: 60...240
            ))
        }

        if let sleepLatencyMinutes {
            indicators.append(SleepIndicator(
                name: "Sleep Latency",
                detail: "Minutes to fall asleep",
                value: sleepLatencyMinutes,
                unit: "min",
                category: .sleepArchitecture,
                source: .appleHealth,
                range: 0...45
            ))
        }

        // Bedtime Consistency — hours from noon so midnight wrap is avoided for 9 PM–2 AM range.
        if let start = asleepStart {
            let rawHour = WakeTiming.hours(of: start)
            // Shift so values < 12 (morning) are treated as next-day (e.g. 1 AM → 13.0)
            let hoursFromNoon = rawHour < 12 ? rawHour + 24 - 12 : rawHour - 12
            indicators.append(SleepIndicator(
                name: "Bedtime Consistency",
                detail: "Time you fell asleep",
                value: hoursFromNoon,
                unit: "bedtime",
                category: .sleepArchitecture,
                source: .appleHealth,
                range: 8...14  // 8 PM to 2 AM relative to noon
            ))
        }

        // Wake time — hours since midnight. Not scored; read against the usual
        // alarm by `WakeTiming`.
        if let end = asleepSamples.map(\.endDate).max() {
            indicators.append(SleepIndicator(
                name: WakeTiming.metricName,
                detail: "Time you woke up",
                value: WakeTiming.hours(of: end),
                unit: "clock",
                category: .sleepArchitecture,
                source: .appleHealth,
                range: 4...11
            ))
        }

        let longAwakeningCount = Double(longMiddleAwakeSamples.count)
        indicators.append(SleepIndicator(
            name: "Long Awakenings",
            detail: "Awake periods 10+ min · 0 = perfect",
            value: longAwakeningCount,
            unit: "x",
            category: .sleepArchitecture,
            source: .appleHealth,
            range: 0...3
        ))

        // REM cycles: merged distinct REM episodes > 5 min.
        // Only calculated when there are actual REM samples (not just unspecified asleep).
        let remCycleCount = countRemCycles(from: samples)
        if remCycleCount > 0 {
            indicators.append(SleepIndicator(
                name: "REM Cycle Count",
                detail: "Distinct REM episodes (≥5 min each)",
                value: Double(remCycleCount),
                unit: "cycles",
                category: .sleepArchitecture,
                source: .appleHealth,
                range: 1...8
            ))
        }

        return indicators
    }

    func sleepDurationHours(from samples: [HKCategorySample]) -> Double {
        unionSleepSeconds(from: samples) { v in
            v == .asleepUnspecified || v == .asleepREM || v == .asleepCore || v == .asleepDeep
        } / 3600
    }

    /// Computes the union of time intervals for samples matching the given filter.
    /// Prevents double-counting when multiple sources (e.g. Oura, Apple Watch) write
    /// overlapping records for the same time period.
    /// Counts distinct REM episodes after merging overlapping samples.
    /// Only episodes longer than `minDuration` are counted (default 5 min).
    func countRemCycles(from samples: [HKCategorySample], minDuration: TimeInterval = 5 * 60) -> Int {
        let intervals = samples
            .compactMap { s -> (Date, Date)? in
                HKCategoryValueSleepAnalysis(rawValue: s.value) == .asleepREM
                    ? (s.startDate, s.endDate) : nil
            }
            .sorted { $0.0 < $1.0 }

        guard !intervals.isEmpty else { return 0 }

        var count = 0
        var start = intervals[0].0
        var end   = intervals[0].1

        for (s, e) in intervals.dropFirst() {
            if s <= end {
                end = max(end, e)
            } else {
                if end.timeIntervalSince(start) >= minDuration { count += 1 }
                start = s
                end   = e
            }
        }
        if end.timeIntervalSince(start) >= minDuration { count += 1 }
        return count
    }

    func unionSleepSeconds(
        from samples: [HKCategorySample],
        filter: (HKCategoryValueSleepAnalysis) -> Bool
    ) -> TimeInterval {
        let intervals = samples
            .compactMap { sample -> (Date, Date)? in
                guard let v = HKCategoryValueSleepAnalysis(rawValue: sample.value), filter(v) else { return nil }
                return (sample.startDate, sample.endDate)
            }
            .sorted { $0.0 < $1.0 }

        guard !intervals.isEmpty else { return 0 }

        var total: TimeInterval = 0
        var start = intervals[0].0
        var end   = intervals[0].1

        for (s, e) in intervals.dropFirst() {
            if s <= end {
                end = max(end, e)
            } else {
                total += end.timeIntervalSince(start)
                start = s
                end   = e
            }
        }
        total += end.timeIntervalSince(start)
        return total
    }

    func buildRecoveryIndicators(
        predicate: NSPredicate,
        sleepWindow: DateInterval?
    ) async -> [SleepIndicator] {
        let hrUnit = HKUnit.count().unitDivided(by: .minute())

        // Use a tight predicate (asleep → awake) for HR so daytime readings are excluded.
        let hrPredicate = sleepWindow.map {
            HKQuery.predicateForSamples(withStart: $0.start, end: $0.end, options: [.strictStartDate, .strictEndDate])
        } ?? predicate

        async let lowestHRStats = fetchMin(for: .heartRate, predicate: hrPredicate, unit: hrUnit)
        async let hrv      = fetchAverage(for: .heartRateVariabilitySDNN, predicate: hrPredicate, unit: .secondUnit(with: .milli))
        async let peakHRV   = fetchMax(for: .heartRateVariabilitySDNN, predicate: hrPredicate, unit: .secondUnit(with: .milli))
        async let respiratory = fetchAverage(for: .respiratoryRate, predicate: hrPredicate, unit: hrUnit)
        async let oxygen    = fetchAverage(for: .oxygenSaturation, predicate: predicate, unit: .percent())
        async let wristTemp = fetchAverage(for: .appleSleepingWristTemperature, predicate: predicate, unit: .degreeCelsius())

        // Median and time to lowest need the raw samples.
        let heartRate = (try? await fetchHeartRateSamples(predicate: hrPredicate)) ?? []
        let timeToLowestFraction: Double? = {
            guard let sleepWindow, sleepWindow.duration > 0,
                  let lowest = heartRate.min(by: { $0.bpm < $1.bpm }) else { return nil }
            return min(max(lowest.date.timeIntervalSince(sleepWindow.start) / sleepWindow.duration, 0), 1)
        }()

        var indicators: [SleepIndicator] = []

        if let value = await lowestHRStats {
            indicators.append(SleepIndicator(
                name: "Lowest Overnight HR",
                detail: "Minimum HR during sleep",
                value: value,
                unit: "bpm",
                category: .recovery,
                source: .appleWatch,
                range: 40...70  // used as fallback when no monthly avg
            ))
        }

        // Median, not mean: a few movement spikes shouldn't move the night's value.
        if let value = TrendMath.median(heartRate.map(\.bpm)) {
            indicators.append(SleepIndicator(
                name: "Overnight Heart Rate",
                detail: "Median HR during sleep",
                value: value,
                unit: "bpm",
                category: .recovery,
                source: .appleWatch,
                range: 45...75
            ))
        }

        if let fraction = timeToLowestFraction {
            indicators.append(SleepIndicator(
                name: "Time to Lowest HR",
                detail: "First third of night = perfect · later = worse",
                value: fraction,
                unit: "fraction",
                category: .recovery,
                source: .appleWatch,
                range: 0...1  // lower = earlier = better (inverted in engine)
            ))
        }

        if let value = await hrv {
            indicators.append(SleepIndicator(
                name: "HRV",
                detail: "Average overnight HRV",
                value: value,
                unit: "ms",
                category: .recovery,
                source: .appleWatch,
                range: 20...90
            ))
        }

        if let sleepWindow, let readings = try? await fetchOvernightHRVReadings(predicate: hrPredicate),
           let overnight = OvernightHRV(readings: readings, asleep: sleepWindow) {
            indicators += overnight.metrics.map { name, value in
                SleepIndicator(name: name, detail: "RMSSD during sleep", value: value, unit: "ms", category: .recovery, source: .appleWatch)
            }
        }

        if let value = await peakHRV {
            indicators.append(SleepIndicator(
                name: "Peak HRV",
                detail: "Highest HRV reading overnight",
                value: value,
                unit: "ms",
                category: .recovery,
                source: .appleWatch,
                range: 30...120
            ))
        }

        if let value = await respiratory {
            indicators.append(SleepIndicator(
                name: "Respiratory Rate",
                detail: "Breathing rate",
                value: value,
                unit: "br/min",
                category: .recovery,
                source: .appleWatch,
                range: 10...20
            ))
        }

        if let value = await oxygen {
            indicators.append(SleepIndicator(
                name: "Blood Oxygen",
                detail: "Average saturation",
                value: value * 100,
                unit: "%",
                category: .recovery,
                source: .appleWatch,
                range: 92...100
            ))
        }

        if let value = await wristTemp {
            indicators.append(SleepIndicator(
                name: "Wrist Temperature",
                detail: "Overnight baseline",
                value: value,
                unit: "°C",
                category: .recovery,
                source: .appleWatch,
                range: 33...36
            ))
        }

        return indicators
    }

    func buildActivityIndicators(predicate: NSPredicate) async -> [SleepIndicator] {
        async let steps = fetchSum(for: .stepCount, predicate: predicate, unit: .count())
        async let activeEnergy = fetchSum(for: .activeEnergyBurned, predicate: predicate, unit: .kilocalorie())
        async let basalEnergy = fetchSum(for: .basalEnergyBurned, predicate: predicate, unit: .kilocalorie())
        async let distance = fetchSum(for: .distanceWalkingRunning, predicate: predicate, unit: .meter())
        async let flights = fetchSum(for: .flightsClimbed, predicate: predicate, unit: .count())
        async let exercise = fetchSum(for: .appleExerciseTime, predicate: predicate, unit: .minute())
        async let stand = fetchSum(for: .appleStandTime, predicate: predicate, unit: .minute())

        var indicators: [SleepIndicator] = []

        if let value = await steps {
            indicators.append(SleepIndicator(
                name: "Steps",
                detail: "Daily total",
                value: value,
                unit: "steps",
                category: .behavior,
                source: .appleHealth,
                range: 2000...12000
            ))
        }

        if let value = await activeEnergy {
            indicators.append(SleepIndicator(
                name: "Active Energy",
                detail: "Calories burned",
                value: value,
                unit: "kcal",
                category: .behavior,
                source: .appleHealth,
                range: 150...900
            ))
        }

        if let value = await basalEnergy {
            indicators.append(SleepIndicator(
                name: "Basal Energy",
                detail: "Resting calories",
                value: value,
                unit: "kcal",
                category: .behavior,
                source: .appleHealth,
                range: 1200...2200
            ))
        }

        if let value = await distance {
            indicators.append(SleepIndicator(
                name: "Distance",
                detail: "Walking + running",
                value: value / 1000,
                unit: "km",
                category: .behavior,
                source: .appleHealth,
                range: 1...12
            ))
        }

        if let value = await flights {
            indicators.append(SleepIndicator(
                name: "Flights Climbed",
                detail: "Daily total",
                value: value,
                unit: "flights",
                category: .behavior,
                source: .appleHealth,
                range: 0...20
            ))
        }

        if let value = await exercise {
            indicators.append(SleepIndicator(
                name: "Exercise Time",
                detail: "Daily minutes",
                value: value,
                unit: "min",
                category: .behavior,
                source: .appleHealth,
                range: 10...90
            ))
        }

        if let value = await stand {
            indicators.append(SleepIndicator(
                name: "Stand Time",
                detail: "Daily minutes",
                value: value,
                unit: "min",
                category: .behavior,
                source: .appleHealth,
                range: 240...720
            ))
        }

        return indicators
    }

    func buildWorkoutIndicators(predicate: NSPredicate) async -> [SleepIndicator] {
        let workouts: [HKWorkout] = (try? await fetchSamples(
            type: HKObjectType.workoutType(),
            predicate: predicate,
            limit: HKObjectQueryNoLimit,
            sort: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
        )) ?? []

        guard !workouts.isEmpty else { return [] }

        let totalDuration = workouts.map(\.duration).reduce(0, +) / 60
        let totalEnergy = workouts.compactMap { $0.totalEnergyBurned?.doubleValue(for: .kilocalorie()) }.reduce(0, +)

        return [
            SleepIndicator(
                name: "Workouts",
                detail: "Sessions logged",
                value: Double(workouts.count),
                unit: "sessions",
                category: .behavior,
                source: .appleHealth,
                range: 0...4
            ),
            SleepIndicator(
                name: "Workout Duration",
                detail: "Total minutes",
                value: totalDuration,
                unit: "min",
                category: .behavior,
                source: .appleHealth,
                range: 0...180
            ),
            SleepIndicator(
                name: "Workout Energy",
                detail: "Calories burned",
                value: totalEnergy,
                unit: "kcal",
                category: .behavior,
                source: .appleHealth,
                range: 0...1200
            )
        ]
    }

    func fetchMin(
        for identifier: HKQuantityTypeIdentifier,
        predicate: NSPredicate,
        unit: HKUnit
    ) async -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: identifier)
        guard let stats = try? await fetchStatistics(type: type, predicate: predicate, options: .discreteMin),
              let quantity = stats.minimumQuantity()
        else { return nil }
        return quantity.doubleValue(for: unit)
    }

    func fetchMax(
        for identifier: HKQuantityTypeIdentifier,
        predicate: NSPredicate,
        unit: HKUnit
    ) async -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: identifier)
        guard let stats = try? await fetchStatistics(type: type, predicate: predicate, options: .discreteMax),
              let quantity = stats.maximumQuantity()
        else { return nil }
        return quantity.doubleValue(for: unit)
    }

    func fetchAverage(
        for identifier: HKQuantityTypeIdentifier,
        predicate: NSPredicate,
        unit: HKUnit
    ) async -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: identifier)
        guard let stats = try? await fetchStatistics(type: type, predicate: predicate, options: .discreteAverage),
              let quantity = stats.averageQuantity()
        else { return nil }
        return quantity.doubleValue(for: unit)
    }

    func fetchSum(
        for identifier: HKQuantityTypeIdentifier,
        predicate: NSPredicate,
        unit: HKUnit
    ) async -> Double? {
        let type = HKObjectType.quantityType(forIdentifier: identifier)
        guard let stats = try? await fetchStatistics(type: type, predicate: predicate, options: .cumulativeSum),
              let quantity = stats.sumQuantity()
        else { return nil }
        return quantity.doubleValue(for: unit)
    }
}
extension HKWorkoutActivityType {
    var displayName: String {
        switch self {
        case .running:                          return "Running"
        case .cycling:                          return "Cycling"
        case .walking:                          return "Walking"
        case .swimming:                         return "Swimming"
        case .yoga:                             return "Yoga"
        case .functionalStrengthTraining:       return "Strength Training"
        case .traditionalStrengthTraining:      return "Strength Training"
        case .highIntensityIntervalTraining:    return "HIIT"
        case .tennis:                           return "Tennis"
        case .soccer:                           return "Soccer"
        case .basketball:                       return "Basketball"
        case .dance:                            return "Dance"
        case .pilates:                          return "Pilates"
        case .rowing:                           return "Rowing"
        case .elliptical:                       return "Elliptical"
        case .stairClimbing:                    return "Stair Climbing"
        case .hiking:                           return "Hiking"
        case .crossCountrySkiing:               return "Cross-Country Skiing"
        case .downhillSkiing:                   return "Skiing"
        case .snowboarding:                     return "Snowboarding"
        case .surfingSports:                    return "Surfing"
        case .golf:                             return "Golf"
        case .baseball:                         return "Baseball"
        case .softball:                         return "Softball"
        case .volleyball:                       return "Volleyball"
        case .badminton:                        return "Badminton"
        case .racquetball:                      return "Racquetball"
        case .squash:                           return "Squash"
        case .tableTennis:                      return "Table Tennis"
        case .barre:                            return "Barre"
        case .boxing:                           return "Boxing"
        case .kickboxing:                       return "Kickboxing"
        case .martialArts:                      return "Martial Arts"
        case .wrestling:                        return "Wrestling"
        case .climbing:                         return "Climbing"
        case .gymnastics:                       return "Gymnastics"
        case .jumpRope:                         return "Jump Rope"
        case .skatingSports:                    return "Skating"
        case .mindAndBody:                      return "Mind & Body"
        case .preparationAndRecovery:           return "Recovery"
        case .flexibility:                      return "Flexibility"
        case .cooldown:                         return "Cooldown"
        case .waterSports:                      return "Water Sports"
        case .handCycling:                      return "Hand Cycling"
        case .other:                            return "Workout"
        default:                                return "Workout"
        }
    }
}

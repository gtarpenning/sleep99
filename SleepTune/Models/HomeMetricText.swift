import Foundation

/// The words and numbers home metrics are shown with.
extension HomeMetric {
    var name: String {
        switch self {
        case .asleep: "Asleep"
        case .rem: "REM"
        case .deep: "Deep"
        case .core: "Core"
        case .bedtime: "Bedtime"
        case .latency: "Fell asleep in"
        case .longWakes: "Long wakes"
        case .efficiency: "Efficiency"
        case .medianHR: "Median HR"
        case .remCycles: "REM cycles"
        case .lowestHR: "Lowest HR"
        case .hrv, .overnightHRV: "HRV"
        case .hrvSteadiness: "HRV swing"
        case .lowestAt: "Lowest at"
        case .stress: "Stress"
        case .breathing: "Breathing"
        case .oxygen: "Oxygen"
        case .peakHRV: "Peak HRV"
        case .wristTemperature: "Wrist temp"
        case .steps: "Steps"
        case .exercise: "Exercise"
        case .peakHR: "Peak HR"
        case .flights: "Flights"
        case .activeEnergy: "Active energy"
        case .vo2Max: "VO₂ max"
        }
    }

    /// `asleepFrom` turns "Lowest at" into a clock time; without it the value
    /// reads as how far into the night it was.
    func text(_ value: Double, asleep: DateInterval? = nil) -> String {
        switch self {
        case .asleep: return DurationText.hoursMinutes(value)
        case .rem, .deep, .core, .exercise, .stress: return Self.minutesText(value)
        case .latency: return "\(Self.whole(value)) min"
        case .bedtime: return Self.clockText(hoursFromNoon: value)
        case .medianHR, .lowestHR, .peakHR: return "\(Self.whole(value)) bpm"
        case .hrv, .overnightHRV, .peakHRV: return "\(Self.whole(value)) ms"
        case .lowestAt:
            guard let asleep else { return "\(Self.whole(value * 100))% in" }
            return Self.clockText(asleep.start.addingTimeInterval(asleep.duration * value))
        case .breathing: return "\(Self.tenths(value)) /min"
        case .efficiency, .hrvSteadiness: return "\(Self.whole(value))%"
        case .oxygen: return "\(Self.tenths(value))%"
        case .wristTemperature:
            return Measurement(value: value, unit: UnitTemperature.celsius)
                .formatted(.measurement(width: .narrow, numberFormatStyle: .number.precision(.fractionLength(1))))
        case .activeEnergy: return "\(Self.whole(value)) kcal"
        case .vo2Max: return Self.tenths(value)
        case .steps, .flights, .longWakes, .remCycles: return Self.whole(value)
        }
    }

    /// Fits a third of a card: "8.4k" for 8,420 steps.
    func shortText(_ value: Double) -> String {
        guard self == .steps, value >= 1_000 else { return text(value).replacing(" bpm", with: "") }
        return "\((value / 1_000).formatted(.number.precision(.fractionLength(value < 99_950 ? 1 : 0))))k"
    }

    /// What cost the points, to open the sentence "… cost 15 of the 20 points you lost."
    func lossName(isUnusual: Bool) -> String {
        guard isUnusual else {
            switch self {
            case .asleep: return "Time asleep"
            case .lowestAt: return "A late lowest heart rate"
            case .breathing: return "Breathing rate"
            case .oxygen: return "Blood oxygen"
            case .wristTemperature: return "Wrist temperature"
            case .rem, .deep, .core: return "\(name) sleep"
            default: return name
            }
        }
        switch self {
        case .asleep: return "Short sleep"
        case .rem, .deep, .core: return "Little \(self == .rem ? "REM" : name.lowercased()) sleep"
        case .bedtime: return "A late bedtime"
        case .latency: return "Falling asleep slowly"
        case .longWakes: return "Long wakes"
        case .efficiency: return "Restless sleep"
        case .medianHR: return "A raised heart rate"
        case .remCycles: return "Few REM cycles"
        case .lowestHR: return "A raised lowest heart rate"
        case .hrv, .overnightHRV: return "Low HRV"
        case .lowestAt: return "A late lowest heart rate"
        case .stress: return "High stress"
        case .breathing: return "Fast breathing"
        case .oxygen: return "Low oxygen"
        case .peakHRV: return "A low HRV peak"
        case .wristTemperature: return "A warm wrist"
        default: return name
        }
    }

    var explanation: String {
        switch self {
        case .asleep:
            "Time spent in any sleep stage, without the time awake. Eight hours or your own best nights earn full points, "
                + "and every hour short costs a third. Under eight hours also limits the whole night's score."
        case .rem: "Minutes of REM sleep. Your better nights of the last 30 set the target."
        case .deep: "Minutes of deep sleep. Your better nights of the last 30 set the target."
        case .core: "Minutes of core sleep, the light sleep between deep and REM."
        case .bedtime:
            "When you fell asleep, against your average of the last 30 nights. Earlier is fine and up to 30 minutes later "
                + "costs nothing. Later than that loses points."
        case .latency: "From getting into bed to falling asleep. Needs a phone or app that records time in bed."
        case .longWakes: "Times you were awake for ten minutes or more between two stretches of sleep."
        case .efficiency: "Share of the night you were really asleep."
        case .medianHR:
            "The middle of all heart rate readings while you slept, so a few spikes don't count."
        case .remCycles: "Separate stretches of REM of five minutes or more."
        case .lowestHR: "The lowest reading while you slept, against your lowest of the last 30 nights."
        case .hrv: "Average heart rate variability while you slept. Your better nights of the last 30 set the target."
        case .lowestAt:
            "When your heart rate was at its lowest. In the first third of the night is best: the later it comes, the longer "
                + "your body was still busy with the day."
        case .stress:
            "How long your heart beat at least 5 a minute faster than usual. Usual is the middle of your median heart rates "
                + "over the last 30 nights. Up to 15 minutes earns full points and four hours earns none."
        case .breathing: "Average breaths a minute while you slept."
        case .oxygen: "Average blood oxygen overnight. 97% or more earns full points."
        case .overnightHRV:
            "The middle of the readings your watch took every five minutes while you slept (RMSSD). Your better nights of the last 30 "
                + "set the target. Older watches measure HRV differently (SDNN) and only a few times a night, so this starts on your "
                + "first night with the new readings."
        case .hrvSteadiness:
            "How much your HRV moved from night to night over the last seven, as a share of its average. Lower is steadier. "
                + "Drinks, short nights and hard weeks push it up. It isn't part of your score."
        case .peakHRV: "The highest of the night's HRV spot checks (SDNN). Only part of your score when there is no HRV for the whole night."
        case .wristTemperature: "Average wrist temperature while you slept. At or under your average is best."
        case .steps: "Steps the day before this night, from your phone and watch without counting any twice."
        case .exercise: "Exercise minutes the day before this night."
        case .peakHR: "Your highest heart rate the day before this night."
        case .flights: "Flights of stairs climbed the day before this night."
        case .activeEnergy: "Energy burned by moving, the day before this night."
        case .vo2Max: "Your watch's latest estimate of cardio fitness. It moves slowly."
        }
    }

    // MARK: - Pieces

    /// To the nearest minute, so one moment reads the same wherever it is shown.
    static func clockText(_ date: Date) -> String {
        let minute = (date.timeIntervalSinceReferenceDate / 60).rounded() * 60
        return Date(timeIntervalSinceReferenceDate: minute).formatted(date: .omitted, time: .shortened)
            .replacing("AM", with: "am").replacing("PM", with: "pm")
    }

    static func clockText(minuteOfDay minute: Double) -> String {
        clockText(Date().startOfDay.addingTimeInterval(minute.rounded() * 60))
    }

    private static func clockText(hoursFromNoon: Double) -> String {
        let minutes = Int((hoursFromNoon * 60).rounded()) + 12 * 60
        let time = Calendar.current.date(bySettingHour: minutes / 60 % 24, minute: minutes % 60, second: 0, of: Date())
        return time.map(clockText) ?? ""
    }

    private static func minutesText(_ value: Double) -> String {
        value.rounded() < 60 ? "\(whole(value)) min" : DurationText.hoursMinutes(value / 60)
    }

    private static func whole(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(0))) }
    private static func tenths(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(1))) }
}

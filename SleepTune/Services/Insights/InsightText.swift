import Foundation

/// The words and numbers insights are shown with.
extension InsightMetric {
    var title: String {
        switch self {
        case .sleepingHR: "Heart rate that night"
        case .hrv: "HRV that night"
        case .duration: "Time asleep"
        case .deep: "Deep sleep"
        case .efficiency: "Sleep efficiency"
        case .nextDaySteps: "Steps the next day"
        }
    }

    var unit: String {
        switch self {
        case .sleepingHR: "bpm"
        case .hrv: "ms"
        case .duration, .deep: "min"
        case .efficiency: "%"
        case .nextDaySteps: "steps"
        }
    }

    var lowerIsBetter: Bool { self == .sleepingHR }

    /// "Higher heart rate", ready for "after drinks".
    func change(up: Bool) -> String {
        switch self {
        case .sleepingHR: up ? "Higher heart rate" : "Lower heart rate"
        case .hrv: up ? "Higher HRV" : "Lower HRV"
        case .duration: up ? "More sleep" : "Less sleep"
        case .deep: up ? "More deep sleep" : "Less deep sleep"
        case .efficiency: up ? "Better sleep efficiency" : "Worse sleep efficiency"
        case .nextDaySteps: up ? "More steps the day" : "Fewer steps the day"
        }
    }

    /// "+4 bpm", "−48 min", "−1,400 steps".
    func changeText(_ delta: Double) -> String {
        "\(signed(delta)) \(unit)".replacing(" %", with: "%")
    }

    /// The number alone, with its sign.
    func signed(_ delta: Double) -> String {
        let value = self == .nextDaySteps ? (delta / 100).rounded() * 100 : delta
        // Small changes in small numbers need the decimal to say anything.
        let digits = [.sleepingHR, .hrv, .efficiency].contains(self) && abs(value) < 2.95 ? 1 : 0
        let text = abs(value).formatted(.number.precision(.fractionLength(0...digits)))
        guard text != "0" else { return text }
        return (value < 0 ? "−" : "+") + text
    }

    /// One night's value: "58 bpm", "6h 40m".
    func valueText(_ value: Double) -> String {
        switch self {
        case .duration: DurationText.hoursMinutes(value / 60)
        case .efficiency: "\(value.formatted(.number.precision(.fractionLength(0))))%"
        default: "\(value.formatted(.number.precision(.fractionLength(0)))) \(unit)"
        }
    }

    /// Axis label: no unit, or the row of numbers gets crowded.
    func axisText(_ value: Double) -> String {
        self == .duration ? "\((value / 60).formatted(.number.precision(.fractionLength(0...1))))h"
            : value.formatted(.number.precision(.fractionLength(0)))
    }

    /// Distances between axis labels that read well.
    var axisSteps: [Double] {
        switch self {
        case .duration: [30, 60, 120, 180, 240]
        case .deep: [10, 15, 30, 60, 120]
        case .nextDaySteps: [1_000, 2_000, 5_000, 10_000, 20_000]
        case .sleepingHR, .hrv, .efficiency: [1, 2, 5, 10, 20, 50]
        }
    }
}

extension AutoTag {
    var name: String {
        switch self {
        case .bigStepDay: "Big step day"
        case .lotsOfStairs: "Lots of stairs"
        case .lotsOfExercise: "Lots of exercise"
        case .lateWorkout: "Late workout"
        case .lateBedtime: "Late bedtime"
        }
    }

    var icon: String {
        switch self {
        case .bigStepDay: "shoeprints.fill"
        case .lotsOfStairs: "figure.stairs"
        case .lotsOfExercise: "figure.run"
        case .lateWorkout: "dumbbell"
        case .lateBedtime: "clock"
        }
    }
}

extension AutoTag {
    /// Why a night got the tag: "14,210 steps. Your big days start at 11,300."
    func reason(_ reading: Reading, night: InsightNight) -> String {
        let value = reading.value.formatted(.number.precision(.fractionLength(0)))
        let limit = reading.limit.formatted(.number.precision(.fractionLength(0)))
        switch self {
        case .bigStepDay: return "\(value) steps. Your big days start at \(limit)."
        case .lotsOfStairs: return "\(value) flights. Your big days start at \(limit)."
        case .lotsOfExercise: return "\(value) min of exercise. Your big days start at \(limit)."
        case .lateWorkout:
            guard let bedtime = night.bedtime, bedtime > reading.value else { return "Your workout ended close to bedtime." }
            return "Your workout ended \(DurationText.hoursMinutes(bedtime - reading.value)) before you fell asleep."
        case .lateBedtime:
            guard let time = night.time(\.bedtime), let usual = night.usualBedtime else { return "Later than usual." }
            return "You fell asleep at \(time.formatted(date: .omitted, time: .shortened)), \(DurationText.hoursMinutes(reading.value - usual)) later than usual."
        }
    }
}

extension InsightNight {
    /// Clock time of a value kept as hours from midnight.
    func time(_ hours: KeyPath<InsightNight, Double?>) -> Date? {
        self[keyPath: hours].map { date.addingTimeInterval($0 * 3600) }
    }
}

extension Int {
    /// "1 night", "3 nights"
    var nightsText: String { self == 1 ? "1 night" : "\(self) nights" }
}

extension InsightBehaviour {
    var name: String {
        switch self {
        case .auto(let tag): tag.name
        case .tag(let tag): tag.name
        case .weekend: "Weekends"
        }
    }

    var icon: String {
        switch self {
        case .auto(let tag): tag.icon
        case .tag(let tag): tag.name.localizedStandardContains("drink") ? "wineglass" : "tag"
        case .weekend: "calendar"
        }
    }

    /// Several nights of it, mid-sentence: "late workouts", "drinks".
    var plural: String {
        switch self {
        case .auto(.bigStepDay): "big step days"
        case .auto(.lotsOfStairs): "lots of stairs"
        case .auto(.lotsOfExercise): "lots of exercise"
        case .auto(.lateWorkout): "late workouts"
        case .auto(.lateBedtime): "late bedtimes"
        // Only an ordinary capital is dropped: "Drinks" but not "CBD".
        case .tag(let tag): tag.name.dropFirst().contains(where: \.isUppercase) ? tag.name : tag.name.lowercased()
        case .weekend: "weekends"
        }
    }

    /// "after drinks", "on weekends"
    var when: String { self == .weekend ? "on weekends" : "after \(plural)" }

    /// Row labels of the dot plot.
    var withLabel: String {
        self == .auto(.lateWorkout) ? "Ends late" : name
    }

    var withoutLabel: String {
        switch self {
        case .auto(.lateWorkout): "Ends early"
        case .auto(.lateBedtime): "Usual time"
        case .auto: "Other days"
        case .tag: "Without"
        case .weekend: "Weekdays"
        }
    }
}

extension Insight<InsightBehaviour> {
    /// Nil when the change is too small or too shaky to have a direction.
    var isGood: Bool? {
        confidence == .learning ? nil : (effect.delta < 0) == metric.lowerIsBetter
    }

    /// "Higher heart rate after drinks"
    var headline: String {
        let change = metric.change(up: effect.delta > 0)
        switch confidence {
        case .clear: return "\(change) \(behaviour.when)"
        case .early: return "Maybe \(change.first?.lowercased() ?? "")\(change.dropFirst()) \(behaviour.when)"
        case .learning: return "No change seen \(behaviour.when)"
        }
    }

    /// "Somewhere between +2 and +6. Clear."
    var certainty: String {
        let margin = 1.96 * effect.standardError
        let range = "Somewhere between \(metric.signed(effect.delta - margin)) and \(metric.changeText(effect.delta + margin))."
        switch confidence {
        case .clear: return "\(range) Clear."
        case .early: return "\(range) Could still be luck."
        case .learning: return "\(effect.nightsWith.nightsText) so far."
        }
    }
}

extension NightPlot {
    /// "Last night 58 bpm, like your other nights after drinks"
    func lastNightText(_ behaviour: InsightBehaviour, _ metric: InsightMetric) -> String? {
        guard let lastNight, let standing else { return nil }
        let place = switch standing {
        case .like: "like"
        case .above: "above"
        case .below: "below"
        }
        let others = lastNight.did ? "your other nights \(behaviour.when)" : behaviour == .weekend ? "most weekdays" : "most nights without"
        return "Last night \(metric.valueText(lastNight.value)), \(place) \(others)"
    }
}

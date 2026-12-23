import Foundation

/// The words body findings are shown with.
extension BodyFindings {
    var bodyAgeLine: String {
        guard let age = bodyAge?.current else {
            return hasBirthday ? "Needs cardio fitness, resting heart rate and a week of activity" : "Needs your birthday from Health"
        }
        return age.differenceText
    }

    var bedtimeLine: String {
        guard let bedtime else { return "Needs \(BestBedtime.minimumNights) nights with HRV" }
        return bedtime.window == nil ? "No time stands out yet" : "When HRV is highest"
    }

    var forecastLine: String {
        if let progress = forecast.progress { return progress.isWatch ? "Learning this watch" : "Learning your nights" }
        return "Within \(ForecastRecord.close.formatted()) bpm"
    }

    var workoutsLine: String {
        guard !workouts.isEmpty else { return "Needs \(WorkoutReadiness.minimumWorkouts) outdoor runs or rides" }
        guard let best = workouts.first(where: { $0.headline != nil }), let finding = best.headline else { return "No difference so far" }
        return "\(finding.measure.rawValue) on \(best.sport.rawValue.lowercased()) after good recovery"
    }
}

extension BodyAge {
    var yearsText: String { Self.tenths(years) }

    var differenceText: String {
        abs(difference) < 0.05 ? "The same as your age"
            : "\(Self.tenths(abs(difference))) years \(difference < 0 ? "younger" : "older") than you are"
    }

    private static func tenths(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(1))) }
}

extension BodyAge.Part {
    var name: String {
        switch factor {
        case .fitness: "Cardio fitness"
        case .steps: "Steps"
        case .exercise: "Exercise"
        case .restingHR: "Resting HR"
        case .hrv: "HRV"
        }
    }

    func text(_ value: Double) -> String {
        switch factor {
        case .fitness: HomeMetric.vo2Max.text(value)
        case .steps: HomeMetric.steps.text(value)
        case .exercise: HomeMetric.exercise.text(value)
        case .restingHR: HomeMetric.lowestHR.text(value)
        case .hrv: HomeMetric.hrv.text(value)
        }
    }

    var yearsText: String {
        let rounded = (years * 10).rounded() / 10
        return rounded == 0 ? "0" : rounded.formatted(.number.precision(.fractionLength(1)).sign(strategy: .always())).replacing("-", with: "−")
    }
}

extension BestBedtime {
    var windowText: String? {
        window.map { isOpenStart ? "Before \(Self.clock($0.upperBound))" : "\(Self.clock($0.lowerBound))–\(Self.clock($0.upperBound))" }
    }

    var gainText: String { "+\(HomeMetric.hrv.text(gain))" }

    /// "11 pm", without minutes that say nothing.
    static func clock(_ hoursFromNoon: Double) -> String { HomeMetric.bedtime.text(hoursFromNoon).replacing(":00", with: "") }
}

extension WorkoutReadiness {
    /// The surest change, if there is one.
    var headline: Finding? {
        findings.filter { $0.confidence != .learning }.min { $0.confidence.rank < $1.confidence.rank }
    }

    var headlineText: String {
        guard let headline else { return "Good recovery hasn't changed your \(sport.rawValue.lowercased()) so far" }
        return "\(headline.measure.rawValue) \(headline.changeText) after good recovery"
    }
}

extension WorkoutReadiness {
    /// What to make of the headline.
    var headlineNote: String? {
        guard let headline else { return nil }
        let isSameEffort = headline.measure != .efficiency
            && findings.contains { $0.measure == .efficiency && $0.confidence == .learning }
        let notes = [
            headline.confidence == .early ? "Could be luck." : nil,
            isSameEffort ? "Speed per heartbeat is about the same, so it may be how hard you chose to go." : nil,
        ].compactMap(\.self)
        return notes.isEmpty ? nil : notes.joined(separator: " ")
    }
}

extension WorkoutReadiness.Finding {
    var changeText: String {
        guard confidence != .learning else { return "No change" }
        return (change / 100).formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always())).replacing("-", with: "−")
    }
}

import Foundation

extension HeartForecast {
    static func whole(_ value: Double) -> String { Int(value.rounded()).formatted() }

    /// "Likely 48 to 54"
    var rangeText: String { "Likely \(Self.whole(low)) to \(Self.whole(high))" }

    /// "Over forecast", with `surpriseText` next to it; nil before the night.
    var surpriseTitle: String? {
        shownSurprise.map { $0 == 0 ? "As forecast" : $0 > 0 ? "Over forecast" : "Under forecast" }
    }

    /// "+5 bpm", or the heart rate itself when it is what was forecast.
    var surpriseText: String? {
        guard let actual, let shownSurprise else { return nil }
        return shownSurprise == 0 ? "\(Self.whole(actual)) bpm" : "\(EveningHeart.text(Double(shownSurprise))) bpm"
    }

    /// "Slept at 55, forecast 50"
    var outcomeText: String? { actual.map { "Slept at \(Self.whole($0)), forecast \(Self.whole(expected))" } }

    var surpriseTone: MetricReading.Tone { isSurprisinglyHigh ? .bad : isSurprisinglyLow ? .good : .usual }

    /// Where the night landed in the range that was forecast, for `RangeTrack`.
    var trackPosition: Double? { actual.map { ($0 - low) / (high - low) } }
}

extension ForecastNight.Reason {
    /// - Parameters:
    ///   - isAhead: Before the night; afterwards "last night" would be the night itself.
    ///   - isWeekend: The day of the week matters only before a weekend morning.
    func name(isAhead: Bool, isWeekend: Bool) -> String {
        switch self {
        case .evening: isAhead ? "This evening" : "The evening"
        case .awake: "Hours awake"
        case .lastNight: isAhead ? "Last night" : "The night before"
        case .other: isWeekend ? "Weekend and lately" : "Lately"
        }
    }
}

extension ForecastRecord {
    /// "78 of 90"
    var closeText: String { "\(closeNights) of \(forecasts.count)" }

    static let explanation = """
        Learned from your own nights: your heart rate that day and evening, how long you were awake, the night before and the last \
        weeks. Each night is forecast from the nights before it only. It doesn't know about drinks, meals or illness, which is why a \
        night far off the forecast is worth a look.
        """
}

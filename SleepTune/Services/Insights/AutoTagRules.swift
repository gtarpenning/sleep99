import Foundation

/// The user's say over automatic tags: which are on, what counts as a late
/// workout, and the nights where a tag was wrong.
struct AutoTagRules: Codable, Sendable, Equatable {
    var switchedOff: Set<AutoTag> = []
    var lateWorkoutHours = AutoTag.defaultLateWorkoutHours
    /// Nights the user took a tag off, by `DayKey`.
    var removed: [AutoTag: Set<String>] = [:]

    var active: [AutoTag] { AutoTag.allCases.filter { !switchedOff.contains($0) } }

    func isRemoved(_ tag: AutoTag, on date: Date) -> Bool {
        removed[tag]?.contains(DayKey.string(for: date)) ?? false
    }

    /// Detected tags for each night, corrections applied.
    func detect(_ tag: AutoTag, in nights: [InsightNight]) -> [Bool?] {
        let found = AutoTag.detect(tag, in: nights, lateWorkoutHours: lateWorkoutHours)
        guard let wrong = removed[tag], !wrong.isEmpty else { return found }
        return zip(found, nights).map { did, night in
            did == true && wrong.contains(DayKey.string(for: night.date)) ? false : did
        }
    }
}

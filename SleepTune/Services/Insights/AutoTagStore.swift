import Foundation
import Observation

/// Keeps `AutoTagRules` between launches.
@MainActor
@Observable
final class AutoTagStore {
    static let lateWorkoutRange = 2.0...6.0
    private static let key = "autoTags.rules"

    private(set) var rules: AutoTagRules
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        rules = defaults.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(AutoTagRules.self, from: $0) } ?? AutoTagRules()
    }

    func setOn(_ isOn: Bool, for tag: AutoTag) {
        if isOn { rules.switchedOff.remove(tag) } else { rules.switchedOff.insert(tag) }
        save()
    }

    func setRemoved(_ isRemoved: Bool, tag: AutoTag, on date: Date) {
        let day = DayKey.string(for: date)
        if isRemoved { rules.removed[tag, default: []].insert(day) } else { rules.removed[tag]?.remove(day) }
        save()
    }

    func setLateWorkoutHours(_ hours: Double) {
        rules.lateWorkoutHours = min(max(hours, Self.lateWorkoutRange.lowerBound), Self.lateWorkoutRange.upperBound)
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(rules) else { return }
        defaults.set(data, forKey: Self.key)
    }
}

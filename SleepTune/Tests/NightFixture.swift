import Foundation
@testable import SleepTune

/// Made-up nights, oldest first, the last one `endingDaysAgo` days ago.
enum NightFixture {
    static func nights(_ count: Int, endingDaysAgo: Int = 1, _ metrics: (Int) -> [String: Double]) -> [NightSummary] {
        (0..<count).compactMap { index in
            Calendar.current.date(byAdding: .day, value: index - count + 1 - endingDaysAgo, to: Date().startOfDay).map {
                NightSummary(night: $0, score: 80, sleepScore: 80, recoveryScore: 80,
                             metrics: ["Sleep Duration": 7].merging(metrics(index)) { $1 }, dayType: DayType.classify(wakeDate: $0))
            }
        }
    }
}

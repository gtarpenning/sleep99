import XCTest
import SwiftUI
@testable import SleepTune

/// Renders the Insights tab from made-up nights; see `ChartSnapshotTests`.
@MainActor
final class InsightSnapshotTests: XCTestCase {
    private let drinks = SleepTag(name: "Drinks"), coffee = SleepTag(name: "Late coffee"), stretch = SleepTag(name: "Stretching")

    private func sample() -> InsightReport {
        let calendar = Calendar.current, today = calendar.startOfDay(for: Date())
        var rng = SeededRandom(seed: 5)
        var days: [SleepTag: Set<String>] = [:]
        let nights = (0..<200).map { i -> InsightNight in
            let date = calendar.date(byAdding: .day, value: i - 199, to: today)!
            var night = InsightNight(date: date, isWeekend: DayType.classify(wakeDate: date) == .weekend)
            let key = DayKey.string(for: date)
            let drank = i % 6 == 1, late = rng.next() < 0.2, walked = rng.next() < 0.25, trained = rng.next() < 0.4
            let evening = trained && rng.next() < 0.5
            if drank { days[drinks, default: []].insert(key) }
            if i >= 150, i % 9 == 0 { days[coffee, default: []].insert(key) }
            if rng.next() < 0.2 { days[stretch, default: []].insert(key) }
            night.bedtime = -0.8 + (late ? 1.5 : 0) + rng.gaussian() * 0.25
            night.steps = 7_000 + (walked ? 6_000 : 0) + rng.gaussian() * 900
            night.flights = 8 + rng.gaussian() * 4
            night.exerciseMinutes = trained ? 50 : 12
            night.workoutEnd = trained ? (evening ? -3.4 : -7) : nil
            night.values = [
                .sleepingHR: 53 + (drank ? 4.5 : 0) + (walked ? 1.8 : 0) + (evening ? 1.6 : 0) + rng.gaussian() * 2.2,
                .hrv: 48 - (drank ? 6 : 0) + rng.gaussian() * 8,
                .duration: 432 - (late ? 48 : 0) - (drank ? 12 : 0) + rng.gaussian() * 30,
                .deep: 62 - (drank ? 8 : 0) + rng.gaussian() * 12,
                .efficiency: 91 + rng.gaussian() * 3,
                .nextDaySteps: 8_000 - (drank ? 900 : 0) + rng.gaussian() * 2_500,
            ]
            return night
        }
        return InsightReport(nights: InsightNight.addingUsualBedtimes(to: nights),
                             tags: [drinks, coffee, stretch].map { ($0, days[$0] ?? []) }, rules: AutoTagRules())
    }

    func testRenderInsights() throws {
        let report = sample()
        XCTAssertEqual(report.top?.behaviour, .tag(drinks))
        try ChartSnapshotTests.write(InsightListView(report: report), name: "insights", width: 353)
        let comparison = try XCTUnwrap(WeekendComparison(report))
        try ChartSnapshotTests.write(WeekendCard(comparison: comparison), name: "insights-weekend", width: 353)
        try ChartSnapshotTests.write(HStack {
            AutoTagChip(tag: .lateWorkout, isRemoved: false)
            AutoTagChip(tag: .bigStepDay, isRemoved: true)
        }, name: "insights-chips", width: 353)
    }

    /// `ScrollView` content doesn't render, so the opened screen is put together here.
    func testRenderInsightDetail() throws {
        let report = sample()
        for (name, behaviour) in [("drinks", InsightBehaviour.tag(drinks)), ("workout", .auto(.lateWorkout)), ("coffee", .tag(coffee))] {
            let entry = try XCTUnwrap(report.entry(for: behaviour))
            guard let insight = entry.headline else {
                try ChartSnapshotTests.write(InsightCountdownView(entry: entry), name: "insight-\(name)", width: 353)
                continue
            }
            try ChartSnapshotTests.write(VStack(alignment: .leading, spacing: 24) {
                InsightDetailHeader(insight: insight)
                NightDotPlot(plot: report.plot(behaviour, insight.metric), insight: insight, showsAxis: true).padding(16).dsCard()
                InsightOverlapCard(behaviour: behaviour, overlap: .init(other: .tag(drinks), shared: 6, total: 11))
                OtherChangesView(insights: Array(entry.insights.dropFirst()))
            }, name: "insight-\(name)", width: 353)
        }
    }

    func testRenderAutoTagPieces() throws {
        let asleep = Calendar.current.startOfDay(for: Date()).addingTimeInterval(-42 * 60)
        try ChartSnapshotTests.write(VStack(spacing: 24) {
            WorkoutTimelineView(name: "Running", start: asleep.addingTimeInterval(-12_600), end: asleep.addingTimeInterval(-9_600), asleep: asleep)
            InsightsEmptyView()
        }, name: "autotag", width: 353)
    }
}

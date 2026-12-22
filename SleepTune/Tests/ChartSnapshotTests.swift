import XCTest
import SwiftUI
@testable import SleepTune

/// Renders dashboard charts with mock data to PNGs under /tmp so chart changes
/// can be eyeballed without driving the simulator UI. Never asserts on pixels.
@MainActor
final class ChartSnapshotTests: XCTestCase {

    func testRenderLastNightChart() throws {
        let view = SleepStagesOverlayChartView(
            stages: MockSleepData.stages,
            heartRate: MockSleepData.heartRateSeries,
            hrv: MockSleepData.hrvSeries,
            respiratoryRate: MockSleepData.rrSeries
        )
        try Self.write(view, name: "lastnight", width: 350)
    }

    func testRenderSleepDebtCard() throws {
        let nights = MockSleepData.nightSummaries(count: 30).map(SleepDebtNight.init)
        let need = SleepDebt.baselineNeed(from: nights)
        let summary = SleepDebt.compute(nights: Array(nights.suffix(14)), need: need, baselineDeepRem: 170)
        try Self.write(SleepDebtCardView(summary: summary), name: "debtcard", width: 390)
    }

    func testRenderTrendChartWithOneToFourMetrics() throws {
        // 120 nights of history, the newest 90 on screen — as the Trends screen
        // does, so the rolling mean is warmed up at the left edge.
        let nights = WakeTiming.annotate(MockSleepData.nightSummaries(count: 120))
        let start = nights[30].night
        func points(_ m: TrendMetric, from: Date = .distantPast) -> [TrendPoint] {
            nights.compactMap { n in m.value(from: n).map { TrendPoint(date: n.night, value: $0) } }
                .filter { $0.date >= from }
        }
        func series(_ m: TrendMetric) -> TrendSeries {
            let p = points(m, from: start)
            let line = TrendMath.rollingMean(points(m), window: 14).filter { $0.date >= start }
            return TrendSeries(metric: m, points: p, line: line, average: TrendMath.mean(p))
        }
        let all: [TrendMetric] = [.sleepingHR, .sleepStress, .wakeLead, .vo2Max]
        XCTAssertGreaterThan(points(.sleepingHR).count, 60)
        XCTAssertGreaterThan(points(.wakeLead).count, 30)
        for count in [1, 2, 4] {
            let shown = all.prefix(count).map(series)
            let card = VStack(alignment: .leading, spacing: 12) {
                VStack(spacing: 8) {
                    ForEach(shown) { TrendLegendRow(series: $0, onRemove: count > 1 ? {} : nil) }
                }
                TrendChart(series: shown, monthly: false).frame(height: 220)
            }
            try Self.write(card, name: "trendchart-\(count)", width: 358)
            // The chip row scrolls horizontally on screen; ImageRenderer can't
            // draw scroll content, so render the row itself at its full width.
            let chips = TrendMetricChipRow(selected: shown.map(\.metric),
                                           canAdd: count < TrendsViewModel.maxMetrics,
                                           onToggle: { _ in })
                .fixedSize()
            try Self.write(chips, name: "trendchips-\(count)", width: 1900)
        }
        let dow = DayOfWeekChart(averages: TrendMath.weekdayAverages(points(.score))).frame(height: 120)
        try Self.write(dow, name: "dow", width: 358)
    }

    func testRenderNightSignals() throws {
        let alarm = 6.0 * 60 + 45
        let early = NightSignalsView(stress: 23, stressAverage: 31, wakeMinute: alarm - 25,
                                     wakeTiming: WakeTiming.classify(wakeMinute: alarm - 25, alarmMinute: alarm))
        try Self.write(early, name: "signals-early", width: 393)
        let atAlarm = NightSignalsView(stress: 58, stressAverage: 31, wakeMinute: alarm + 1,
                                       wakeTiming: WakeTiming.classify(wakeMinute: alarm + 1, alarmMinute: alarm))
        try Self.write(atAlarm, name: "signals-alarm", width: 393)
        let noAlarm = NightSignalsView(stress: nil, stressAverage: nil, wakeMinute: 8 * 60 + 12, wakeTiming: nil)
        try Self.write(noAlarm, name: "signals-noalarm", width: 393)
    }

    func testRenderCorrelationsCard() throws {
        let nights = MockSleepData.nightSummaries(count: 90)
        let f = CorrelationEngine.compute(nights: nights)
        try Self.write(CorrelationsCardView(findings: f, fitnessSentence: CorrelationEngine.fitnessSentence(nights: nights), nightCount: nights.count), name: "corrcard", width: 358)
    }

    func testRenderStreamlinedPieces() throws {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let snap = DailyActivitySnapshot(
            date: cal.date(byAdding: .day, value: -1, to: today)!,
            steps: 9412, activeCalories: 612, exerciseMinutes: 46, standMinutes: 660,
            floorsClimbed: 14, peakHR: 162, vo2Max: 44.1, workouts: []
        )
        let stats: [String: MetricStats] = [
            "steps": MetricStats(avg: 8100, min: 2000, max: 15000, count: 30),
            "ex": MetricStats(avg: 52, min: 0, max: 120, count: 30),
            "peakhr": MetricStats(avg: 160, min: 120, max: 182, count: 30),
        ]
        try Self.write(
            InsightsBlockView(tagCorrelations: [], activitySnapshot: snap, activityMonthlyStats: stats, selectedDate: today),
            name: "activitystrip", width: 393)

        let scores: [Double] = [72, 78, 65, 81, 84, 77, 81]
        let pts = scores.enumerated().map { i, s in
            SleepScoreTrendPoint(date: cal.date(byAdding: .day, value: i - 6, to: today)!, score: s, sleepScore: s, recoveryScore: s)
        }
        try Self.write(TrendSparkline(points: pts).frame(height: 34), name: "sparkline", width: 200)

        let card = BreakdownCard(title: "Sleep", iconName: "moon.fill", score: 81, accentColor: DS.sleepArc,
                                 metrics: [CardMetric(name: "Duration", value: "6h 31m", source: .appleHealth),
                                           CardMetric(name: "REM Sleep", value: "115m", source: .appleHealth)],
                                 showsDisclosure: true)
        try Self.write(card, name: "breakdowncard", width: 180)
    }

    func testRenderTagInsights() throws {
        let tag = SleepTag(id: UUID(), name: "Drinks")
        let drinks = TagCorrelation(
            tag: tag, taggedNights: 12, avgScoreTagged: 61, avgScoreBaseline: 78,
            metricImpacts: [.init(metricName: "Overnight Heart Rate", unit: "bpm", taggedAvg: 63, baselineAvg: 54, lowerIsBetter: true),
                            .init(metricName: "Sleep Duration", unit: "hr", taggedAvg: 6.4, baselineAvg: 7.3, lowerIsBetter: false)],
            nextDayImpacts: [.init(metricName: "Exercise", unit: "min", taggedAvg: 14, baselineAvg: 38, lowerIsBetter: false)])
        try Self.write(InsightsBlockView(tagCorrelations: [drinks], activitySnapshot: nil, activityMonthlyStats: [:],
                                         selectedDate: Date()), name: "taginsights", width: 393)
        let sections = VStack(spacing: 24) {
            MetricImpactsSection(title: "That Night", impacts: drinks.metricImpacts)
            MetricImpactsSection(title: "The Next Day", impacts: drinks.nextDayImpacts ?? [])
            MetricImpactsSection(title: "The Next Day", impacts: [])
        }
        try Self.write(sections, name: "tagsections", width: 345)
        let empty = SleepScoreSummary(date: Date(), score: 0, trend: 0, sleepScore: 0, recoveryScore: 0,
                                      confidence: 0, primarySource: .appleHealth)
        try Self.write(ScoreHeroView(summary: empty, date: Date(), bins: [], hrDeviation: 0,
                                     onPreviousDay: {}, onNextDay: {}), name: "nosleep", width: 393)
    }

    static func write<V: View>(_ view: V, name: String, width: CGFloat) throws {
        let wrapped = view
            .frame(width: width)
            .padding(16)
            .background(DS.bg)
            .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: wrapped)
        renderer.scale = 3
        guard let image = renderer.uiImage, let data = image.pngData() else {
            return XCTFail("render failed for \(name)")
        }
        let url = URL(fileURLWithPath: "/tmp/st-snap-\(name).png")
        try data.write(to: url)
    }
}

import XCTest
import SwiftUI
@testable import SleepTune

/// Renders charts with mock data to PNGs under /tmp so chart changes
/// can be eyeballed without driving the simulator UI. Never asserts on pixels.
@MainActor
final class ChartSnapshotTests: XCTestCase {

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

    func testRenderCorrelationsCard() throws {
        let nights = MockSleepData.nightSummaries(count: 90)
        let f = CorrelationEngine.compute(nights: nights)
        try Self.write(CorrelationsCardView(findings: f, fitnessSentence: CorrelationEngine.fitnessSentence(nights: nights), nightCount: nights.count), name: "corrcard", width: 358)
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

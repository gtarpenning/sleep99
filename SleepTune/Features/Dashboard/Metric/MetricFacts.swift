import SwiftUI

struct MetricFacts: View {
    let metric: HomeMetric
    let reading: MetricReading?
    let history: MetricHistory
    /// The value that earns full points.
    let target: Double?
    let insight: Insight<InsightBehaviour>?
    let best: BestBedtime?

    var body: some View {
        FactCard {
            if let weekday = history.weekday { FactRow("Weekdays", metric.text(weekday)) }
            if let weekend = history.weekend { FactRow("Weekends", metric.text(weekend)) }
            if let target { FactRow("Target", targetText(target)) }
            if let reading, reading.pointsPossible > 0 {
                FactRow("Points", "\(reading.pointsPossible - reading.pointsLost) of \(reading.pointsPossible)")
            }
            if let best, let window = best.windowText {
                NavigationLink(value: HomeRoute.bestBedtime) {
                    FactRow(name: "Best for you") {
                        HStack(spacing: 8) {
                            Text(window)
                            DisclosureChevron()
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            if let insight {
                NavigationLink(value: HomeRoute.insight(insight.behaviour)) {
                    FactRow(name: "After \(insight.behaviour.plural)") {
                        HStack(spacing: 8) {
                            InsightPill(insight: insight)
                            DisclosureChevron()
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            MeasuredRow(text: metric.explanation)
        }
    }

    private func targetText(_ target: Double) -> String {
        switch metric {
        case .bedtime: "By \(metric.text(target + 0.5))"
        case .lowestAt: "First third of the night"
        case .oxygen: metric.text(max(target, 97))
        case .rem: metric.text(max(target, 90))
        case .deep: metric.text(max(target, 60))
        case .core: metric.text(max(target, 180))
        case .efficiency: metric.text(max(target, 90))
        default: metric.text(target)
        }
    }
}

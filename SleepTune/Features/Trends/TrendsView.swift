import Charts
import SwiftUI

/// Long-range view of every metric. The chart starts with one metric; chips
/// add up to three more, each drawn against its own colour-matched axis. Also
/// holds the day-type filter, a day-of-week breakdown and the correlations.
struct TrendsView: View {
    @State var viewModel: TrendsViewModel

    var body: some View {
        ZStack {
            DS.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    rangeBar
                    TrendMetricChips(
                        selected: viewModel.selected,
                        canAdd: viewModel.canAddMetric,
                        onToggle: { viewModel.toggle($0) }
                    )
                    TrendChartCard(viewModel: viewModel)
                    dayOfWeekCard
                    CorrelationsCardView(findings: viewModel.correlations,
                                         fitnessSentence: viewModel.fitnessSentence,
                                         nightCount: viewModel.correlationNights)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
        }
        .navigationTitle("Trends")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .task { await viewModel.load() }
    }

    // MARK: - Controls

    private var rangeBar: some View {
        HStack(spacing: 8) {
            Picker("Range", selection: $viewModel.range) {
                ForEach(TrendRange.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .colorScheme(.dark)

            Picker("Days", selection: $viewModel.dayFilter) {
                ForEach(DayTypeFilter.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .colorScheme(.dark)
            .frame(width: 130)
        }
    }

    // MARK: - Day of week

    private var dayOfWeekCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Score by day of week")
                .font(.headline)
                .foregroundStyle(DS.textPrimary)
            Text("Night of the week, over the selected range.")
                .font(.caption)
                .foregroundStyle(DS.textSecondary)
            DayOfWeekChart(averages: viewModel.weekdayScores)
                .frame(height: 120)
        }
        .padding(16)
        .background(DS.surface, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(DS.border, lineWidth: 0.5))
    }
}

// MARK: - Metric chips

/// Every chartable metric as a toggle: "+" adds it to the chart, "×" takes it
/// off. The last metric on the chart can't be removed, and chips that would
/// exceed the limit are dimmed.
struct TrendMetricChips: View {
    let selected: [TrendMetric]
    let canAdd: Bool
    let onToggle: (TrendMetric) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            TrendMetricChipRow(selected: selected, canAdd: canAdd, onToggle: onToggle)
        }
        .scrollIndicators(.hidden)
    }
}

/// The chips themselves, without the scroll view, so the row can be rendered
/// on its own in snapshot tests.
struct TrendMetricChipRow: View {
    let selected: [TrendMetric]
    let canAdd: Bool
    let onToggle: (TrendMetric) -> Void

    var body: some View {
        HStack(spacing: 8) {
            ForEach(TrendMetric.sleepMetrics + TrendMetric.activityMetrics) { metric in
                let isSelected = selected.contains(metric)
                TrendMetricChip(
                    metric: metric,
                    isSelected: isSelected,
                    isRemovable: isSelected && selected.count > 1,
                    action: { onToggle(metric) }
                )
                // The last metric stays enabled so it keeps its full colour;
                // the view model ignores a request to remove it.
                .disabled(!isSelected && !canAdd)
            }
        }
    }
}

private struct TrendMetricChip: View {
    let metric: TrendMetric
    let isSelected: Bool
    let isRemovable: Bool
    let action: () -> Void

    private var hint: String {
        guard isSelected else { return "Adds it to the chart" }
        return isRemovable ? "Removes it from the chart" : "The chart needs at least one metric"
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if !isSelected {
                    Image(systemName: "plus")
                        .font(.caption2.weight(.bold))
                }
                Text(metric.title)
                if isRemovable {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.bold))
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(isSelected ? DS.bg : DS.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(isSelected ? metric.color : DS.surfaceHigh, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(metric.title)
        .accessibilityHint(hint)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Chart card

private struct TrendChartCard: View {
    let viewModel: TrendsViewModel

    private var hasData: Bool {
        viewModel.series.contains { $0.points.count >= 3 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 8) {
                ForEach(viewModel.series) { series in
                    TrendLegendRow(
                        series: series,
                        onRemove: viewModel.series.count > 1 ? { viewModel.toggle(series.metric) } : nil
                    )
                }
            }

            if hasData {
                TrendChart(series: viewModel.series, monthly: viewModel.range.usesMonthlyBuckets)
                    .frame(height: 220)
            } else {
                Text(viewModel.isLoading ? "Loading…" : "Not enough nights yet. Keep syncing.")
                    .font(.subheadline)
                    .foregroundStyle(DS.textTertiary)
                    .frame(height: 180)
                    .frame(maxWidth: .infinity)
            }

            if let sentence = viewModel.trendSentence {
                Text(sentence)
                    .font(.footnote)
                    .foregroundStyle(DS.textSecondary)
            }
        }
        .padding(16)
        .background(DS.surface, in: .rect(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(DS.border, lineWidth: 0.5))
    }
}

/// One line of the chart's key: colour, name, average, and a remove button
/// when more than one metric is showing.
struct TrendLegendRow: View {
    let series: TrendSeries
    let onRemove: (() -> Void)?

    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(series.metric.color)
                .frame(width: 14, height: 3)
            Text(series.metric.isActivity ? "\(series.metric.title) (prev. day)" : series.metric.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DS.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 8)
            ViewThatFits(in: .horizontal) {
                Text(detail(withNights: true))
                Text(detail(withNights: false))
            }
            .font(.caption)
            .foregroundStyle(DS.textSecondary)
            .monospacedDigit()
            .lineLimit(1)
            if let onRemove {
                Button("Remove \(series.metric.title)", systemImage: "xmark.circle.fill", action: onRemove)
                    .labelStyle(.iconOnly)
                    .font(.subheadline)
                    .foregroundStyle(DS.textTertiary)
                    .buttonStyle(.plain)
            }
        }
    }

    private func detail(withNights: Bool) -> String {
        guard let average = series.average else { return "no data" }
        let text = "avg \(series.metric.format(average))"
        return withNights ? "\(text) · \(series.points.count) nights" : text
    }
}

// MARK: - Chart

/// A series plus the value range it is stretched over. Every metric fills the
/// chart's height on its own scale, so lines with different units can share it.
private struct ScaledTrendSeries: Identifiable {
    let series: TrendSeries
    let range: ClosedRange<Double>

    var id: String { series.id }
    var metric: TrendMetric { series.metric }

    /// Units are spelled out only when the axis belongs to this metric alone.
    let showsUnits: Bool

    /// - Parameter showsNightlyDots: Whether individual nights are drawn. The
    ///   range then has to cover them; otherwise it hugs the smoothed line.
    init(_ series: TrendSeries, showsNightlyDots: Bool, showsUnits: Bool) {
        self.series = series
        self.showsUnits = showsUnits
        range = TrendChart.padded((showsNightlyDots ? series.points : series.line).map(\.value))
    }

    /// Position on the shared 0–1 axis.
    func y(_ value: Double) -> Double {
        (value - range.lowerBound) / (range.upperBound - range.lowerBound)
    }

    /// This metric's own value at a 0–1 axis position.
    func label(at position: Double) -> String {
        let value = range.lowerBound + position * (range.upperBound - range.lowerBound)
        return showsUnits ? metric.format(value) : metric.axisText(value)
    }
}

struct TrendChart: View {
    let series: [TrendSeries]
    let monthly: Bool

    @State private var scrub: Date?

    private static let ticks: [Double] = [0, 0.5, 1]

    nonisolated static func padded(_ v: [Double]) -> ClosedRange<Double> {
        guard let lo = v.min(), let hi = v.max() else { return 0...1 }
        let pad = max((hi - lo) * 0.12, 0.5)
        return (lo - pad)...(hi + pad)
    }

    var body: some View {
        let shown = series.filter { !$0.points.isEmpty }
        let single = shown.count == 1
        let scaled = shown.map { ScaledTrendSeries($0, showsNightlyDots: single && !monthly, showsUnits: single) }
        // Axes alternate sides in the order metrics were added: 1st and 3rd on
        // the right, 2nd and 4th on the left.
        let trailing = scaled.enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element)
        let leading = scaled.enumerated().filter { !$0.offset.isMultiple(of: 2) }.map(\.element)

        Chart {
            ForEach(scaled) { s in
                TrendSeriesMarks(scaled: s, monthly: monthly, single: single)
            }
            if let scrub, let date = nearestDate(to: scrub, in: scaled) {
                RuleMark(x: .value("Selected", date))
                    .foregroundStyle(DS.textTertiary)
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(position: .top, alignment: .center,
                                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        TrendTooltip(date: date, monthly: monthly, rows: tooltipRows(at: date, in: scaled))
                    }
            }
        }
        .chartYScale(domain: -0.08...1.1)
        .chartYAxis {
            AxisMarks(position: .trailing, values: Self.ticks) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(DS.border)
                AxisValueLabel {
                    TrendAxisLabel(series: trailing, position: value.as(Double.self) ?? 0, alignment: .leading)
                }
            }
            AxisMarks(position: .leading, values: leading.isEmpty ? [] : Self.ticks) { value in
                AxisValueLabel {
                    TrendAxisLabel(series: leading, position: value.as(Double.self) ?? 0, alignment: .trailing)
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                AxisValueLabel(format: monthly ? .dateTime.month(.abbreviated) : .dateTime.month(.abbreviated).day())
                    .font(.caption2).foregroundStyle(DS.textTertiary)
            }
        }
        .chartXSelection(value: $scrub)
        .chartLegend(.hidden)
    }

    private func source(_ s: ScaledTrendSeries) -> [TrendPoint] {
        monthly ? s.series.line : s.series.points
    }

    private func nearest(_ points: [TrendPoint], to date: Date) -> TrendPoint? {
        points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    /// Snaps the scrub position to a night (or month) the first metric has.
    private func nearestDate(to date: Date, in scaled: [ScaledTrendSeries]) -> Date? {
        scaled.first.flatMap { nearest(source($0), to: date) }?.date
    }

    private func tooltipRows(at date: Date, in scaled: [ScaledTrendSeries]) -> [TrendTooltip.Row] {
        let tolerance: TimeInterval = 86_400 * (monthly ? 20 : 0.75)
        return scaled.compactMap { s in
            guard let point = nearest(source(s), to: date),
                  abs(point.date.timeIntervalSince(date)) <= tolerance else { return nil }
            return TrendTooltip.Row(metric: s.metric, text: s.metric.format(point.value))
        }
    }
}

/// Marks for one metric. On its own a metric gets nightly dots and an average
/// line (or monthly bars); alongside others it is a single clean line.
private struct TrendSeriesMarks: ChartContent {
    let scaled: ScaledTrendSeries
    let monthly: Bool
    let single: Bool

    var body: some ChartContent {
        if single && !monthly {
            ForEach(scaled.series.points) { p in
                PointMark(x: .value("Date", p.date), y: .value("Value", scaled.y(p.value)))
                    .foregroundStyle(scaled.metric.color.opacity(0.28))
                    .symbolSize(10)
            }
        }
        ForEach(scaled.series.line) { p in
            if single && monthly {
                BarMark(x: .value("Date", p.date, unit: .month), y: .value("Value", scaled.y(p.value)))
                    .foregroundStyle(scaled.metric.color.opacity(0.8))
                    .cornerRadius(3)
            } else {
                LineMark(x: .value("Date", p.date), y: .value("Value", scaled.y(p.value)),
                         series: .value("Metric", scaled.metric.rawValue))
                    .foregroundStyle(scaled.metric.color)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                    .interpolationMethod(.catmullRom)
            }
        }
        if single, let average = scaled.series.average {
            RuleMark(y: .value("Average", scaled.y(average)))
                .foregroundStyle(scaled.metric.color.opacity(0.5))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
        }
    }
}

/// Axis tick label: one value per metric on that side, in the metric's colour.
private struct TrendAxisLabel: View {
    let series: [ScaledTrendSeries]
    let position: Double
    let alignment: HorizontalAlignment

    var body: some View {
        VStack(alignment: alignment, spacing: 0) {
            ForEach(series) { s in
                Text(s.label(at: position))
                    .font(.caption2)
                    .foregroundStyle(s.metric.color)
                    .monospacedDigit()
            }
        }
    }
}

private struct TrendTooltip: View {
    struct Row: Identifiable {
        let metric: TrendMetric
        let text: String
        var id: String { metric.rawValue }
    }

    let date: Date
    let monthly: Bool
    let rows: [Row]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(date.formatted(monthly ? .dateTime.month(.wide).year() : .dateTime.month(.abbreviated).day()))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(DS.textSecondary)
            ForEach(rows) { row in
                HStack(spacing: 5) {
                    Circle().fill(row.metric.color).frame(width: 5, height: 5)
                    Text(row.text)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DS.textPrimary)
                        .monospacedDigit()
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(DS.border, lineWidth: 0.5))
    }
}

// MARK: - Day of week bars

struct DayOfWeekChart: View {
    let averages: [Int: (avg: Double, n: Int)]
    private let labels = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]

    var body: some View {
        Chart {
            ForEach(1...7, id: \.self) { wd in
                if let a = averages[wd] {
                    BarMark(x: .value("Day", labels[wd - 1]), y: .value("Score", a.avg))
                        .foregroundStyle(DS.scoreColor(for: a.avg).opacity(0.85))
                        .cornerRadius(4)
                        .annotation(position: .top) {
                            Text("\(Int(a.avg.rounded()))").font(.system(size: 9, weight: .semibold)).foregroundStyle(DS.textSecondary)
                        }
                }
            }
        }
        .chartXScale(domain: labels)
        .chartYScale(domain: 0...100)
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks { _ in AxisValueLabel().font(.caption2).foregroundStyle(DS.textTertiary) }
        }
    }
}

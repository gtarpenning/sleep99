import SwiftUI

struct TagCorrelationDetailSheet: View {
    let correlation: TagCorrelation
    @State private var selectedDetent: PresentationDetent = .fraction(0.85)

    var body: some View {
        NavigationStack {
            ZStack {
                DS.bg.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 24) {
                        scoreImpactHero
                        MetricImpactsSection(title: "That Night", impacts: correlation.metricImpacts)
                        if let nextDay = correlation.nextDayImpacts {
                            MetricImpactsSection(title: "The Next Day", impacts: nextDay)
                        }
                        footerNote
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 28)
                }
            }
            .navigationTitle("\"\(correlation.tag.name)\"")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { CloseButton() }
            }
        }
        .presentationDetents([.fraction(0.85), .large], selection: $selectedDetent)
        .presentationBackground(DS.bg)
        .presentationCornerRadius(28)
    }

    // MARK: - Score hero

    private var scoreImpactHero: some View {
        let delta = correlation.scoreDelta
        let color: Color = delta < 0 ? .red.opacity(0.85) : DS.purple

        return VStack(spacing: 8) {
            Text("Sleep Score Impact")
                .font(.caption.weight(.semibold))
                .tracking(1.2)
                .textCase(.uppercase)
                .foregroundStyle(DS.textTertiary)

            HStack(alignment: .lastTextBaseline, spacing: 4) {
                Text("\(delta >= 0 ? "+" : "")\(Int(delta.rounded()))")
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundStyle(color)
                    .monospacedDigit()
                Text("pts")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(DS.textSecondary)
            }

            HStack(spacing: 16) {
                statPill(label: "Tagged avg", value: "\(Int(correlation.avgScoreTagged.rounded()))")
                Text("vs")
                    .font(.caption)
                    .foregroundStyle(DS.textTertiary)
                statPill(label: "Baseline avg", value: "\(Int(correlation.avgScoreBaseline.rounded()))")
            }

            Text("\(correlation.taggedNights) tagged nights analyzed")
                .font(.caption)
                .foregroundStyle(DS.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .dsCard(20)
    }

    private func statPill(label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(DS.textPrimary)
                .monospacedDigit()
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(DS.textTertiary)
        }
    }

    private var footerNote: some View {
        Text("Based on \(correlation.taggedNights) nights tagged \"\(correlation.tag.name)\" vs \(Int(correlation.avgScoreBaseline.rounded())) avg on untagged nights. Correlations may not indicate causation.")
            .font(.caption2)
            .foregroundStyle(DS.textTertiary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 8)
    }
}

// MARK: - MetricImpactsSection

struct MetricImpactsSection: View {
    let title: String
    let impacts: [MetricImpact]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(DS.textTertiary)

            VStack(spacing: 2) {
                if impacts.isEmpty {
                    Text("No clear change")
                        .font(.footnote)
                        .foregroundStyle(DS.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
                ForEach(impacts.prefix(8)) { impact in
                    MetricImpactRow(impact: impact)
                }
            }
            .dsCard(16)
        }
    }
}

// MARK: - MetricImpactRow

private struct MetricImpactRow: View {
    let impact: MetricImpact

    private var deltaColor: Color {
        impact.isHarmful ? .red.opacity(0.8) : DS.purple
    }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(impact.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DS.textPrimary)
                HStack(spacing: 4) {
                    Text(impact.baselineText)
                        .foregroundStyle(DS.textSecondary)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(DS.textTertiary)
                    Text(impact.taggedText)
                        .foregroundStyle(DS.textPrimary)
                }
                .font(.system(size: 12))
            }
            Spacer(minLength: 0)
            Text(impact.deltaText)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(deltaColor)
                .monospacedDigit()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

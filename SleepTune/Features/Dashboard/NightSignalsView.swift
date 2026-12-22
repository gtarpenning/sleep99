import SwiftUI

/// Two unscored readings for the night, under the Sleep / Recovery cards:
/// sleep stress (overnight HR + HRV) and how the wake-up landed against the
/// usual alarm. Each tile is omitted when its data is missing.
struct NightSignalsView: View {
    /// Sleep Stress, 0–100.
    let stress: Double?
    /// 30-day average stress, if there is one.
    let stressAverage: Double?
    let wakeMinute: Double?
    let wakeTiming: WakeTiming.Result?

    var body: some View {
        if stress != nil || wakeMinute != nil {
            HStack(spacing: 10) {
                if let stress {
                    SignalTile(
                        title: "Sleep stress",
                        iconName: "waveform.path.ecg",
                        value: stress.formatted(.number.precision(.fractionLength(0))),
                        valueColor: SleepStressStyle.color(for: stress),
                        caption: stressCaption(stress)
                    )
                }
                if let wakeMinute {
                    SignalTile(
                        title: "Wake",
                        iconName: "alarm",
                        value: wakeTiming.map(WakeTiming.headline(for:)) ?? WakeTiming.clockText(minuteOfDay: wakeMinute),
                        valueColor: wakeColor,
                        caption: wakeTiming.map { WakeTiming.detail(for: $0) } ?? "No regular alarm"
                    )
                }
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
    }

    private func stressCaption(_ stress: Double) -> String {
        let label = SleepStress.label(for: stress)
        guard let stressAverage else { return label }
        return "\(label) · avg \(stressAverage.formatted(.number.precision(.fractionLength(0))))"
    }

    private var wakeColor: Color {
        switch wakeTiming?.kind {
        case .beforeAlarm: return DS.green
        case .atAlarm:     return SleepStressStyle.elevated
        case .sleptIn, nil: return DS.textPrimary
        }
    }
}

enum SleepStressStyle {
    static let moderate = Color(red: 0.95, green: 0.77, blue: 0.06)
    static let elevated = Color(red: 1.0, green: 0.62, blue: 0.04)

    static func color(for score: Double) -> Color {
        switch score {
        case ..<25: return DS.green
        case ..<50: return moderate
        case ..<75: return elevated
        default:    return .red.opacity(0.9)
        }
    }
}

private struct SignalTile: View {
    let title: String
    let iconName: String
    let value: String
    let valueColor: Color
    let caption: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: iconName)
                    .foregroundStyle(valueColor)
                Text(title)
                    .foregroundStyle(DS.textSecondary)
            }
            .font(.caption.weight(.semibold))
            Text(value)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(valueColor)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(caption)
                .font(.caption2)
                .foregroundStyle(DS.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .dsCard(16)
        .accessibilityElement(children: .combine)
    }
}

import SwiftUI

/// What the lines say: their averages, or their values where a finger is.
struct NightReadout: View {
    let timeline: NightTimeline
    let lines: [NightLine]
    let scrub: Double?

    private var moment: String {
        guard let scrub else { return "Average asleep" }
        let date = timeline.date(at: scrub)
        return ([HomeMetric.clockText(date)] + (timeline.stage(at: date).map { [$0.displayName] } ?? [])).joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(moment)
                .font(.footnote)
                .foregroundStyle(scrub == nil ? DS.textSecondary : DS.textPrimary)
            HStack(alignment: .firstTextBaseline) {
                ForEach(lines) { line in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(scrub.map { line.value(at: $0).map(line.signal.text) ?? "–" } ?? line.signal.text(line.average))
                            .font(.system(.title3, design: .rounded, weight: .bold))
                            .foregroundStyle(line.signal.color)
                        Text(line.signal.rawValue)
                            .font(.caption)
                            .foregroundStyle(DS.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

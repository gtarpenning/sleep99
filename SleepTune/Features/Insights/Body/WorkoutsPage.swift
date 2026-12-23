import SwiftUI

struct WorkoutsPage: View {
    let workouts: [WorkoutReadiness]
    @State private var sport: WorkoutOutput.Sport?
    @State private var measure: WorkoutReadiness.Measure?

    var body: some View {
        DetailPage(title: "Recovery and workouts") {
            if let shown = workouts.first(where: { $0.sport == sport }) ?? workouts.first {
                let finding = shown.findings.first { $0.measure == measure } ?? shown.headline ?? shown.findings[0]
                if workouts.count > 1 {
                    Picker("Sport", selection: Binding { shown.sport } set: { sport = $0 }) {
                        ForEach(workouts, id: \.sport) { Text($0.sport.rawValue).tag($0.sport) }
                    }
                    .pickerStyle(.segmented)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(shown.headlineText)
                        .font(.title2.bold())
                        .foregroundStyle(DS.textPrimary)
                    if let note = shown.headlineNote {
                        Text(note)
                            .font(.subheadline)
                            .foregroundStyle(DS.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                WorkoutChart(finding: finding, limit: shown.limit)
                    .frame(height: 200)
                    .padding(14)
                    .dsCard()
                FactCard {
                    ForEach(shown.findings) { row in
                        Button { measure = row.measure } label: {
                            FactRow(name: row.measure.rawValue) {
                                HStack(spacing: 8) {
                                    InsightPill(text: row.changeText, confidence: row.confidence, isGood: row.isGood)
                                    Image(systemName: row.id == finding.id ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(row.id == finding.id ? DS.recoveryArc : DS.connector)
                                        .accessibilityHidden(true)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(row.id == finding.id ? .isSelected : [])
                        .accessibilityHint("Draws it in the chart")
                    }
                }
                FactCard {
                    FactRow("\(shown.sport.rawValue) compared", shown.workouts.formatted())
                    MeasuredRow(text: """
                        Each dot is one workout, at the recovery score you woke up with. Its height is how far it was from your other \
                        workouts within 45 days, so getting fitter over the year doesn't count. Good recovery is the better half of those \
                        mornings, \(shown.limit.formatted(.number.precision(.fractionLength(0)))) or more. Outdoor workouts of at least ten \
                        minutes and one kilometre. A dashed outline could still be luck.
                        """)
                }
            }
        }
    }
}

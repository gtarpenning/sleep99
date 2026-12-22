import SwiftUI

/// What counts as late, against the user's own usual bedtime.
struct LateWorkoutLimitView: View {
    let store: AutoTagStore
    let usualBedtime: Date?

    private var hours: Binding<Double> {
        Binding { store.rules.lateWorkoutHours } set: { store.setLateWorkoutHours($0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DSSectionHeader(title: "Counts as late")
            VStack(alignment: .leading, spacing: 6) {
                Stepper(value: hours, in: AutoTagStore.lateWorkoutRange, step: 1) {
                    Text("Ends less than \(hours.wrappedValue.formatted()) h")
                        .font(.body)
                        .foregroundStyle(DS.textPrimary)
                }
                Text(usualBedtime.map { "before your usual bedtime, \($0.formatted(date: .omitted, time: .shortened))" }
                     ?? "before your usual bedtime")
                    .font(.footnote)
                    .foregroundStyle(DS.textSecondary)
            }
            .padding(16)
            .dsCard()
        }
    }
}

import SwiftUI

struct HomeDateRow: View {
    let date: Date
    let isSyncing: Bool
    let onShift: (Int) -> Void

    var body: some View {
        HStack {
            DayArrowButton(title: "Previous night", icon: "chevron.left") { onShift(-1) }
            VStack(spacing: 1) {
                Text(date, format: .dateTime.weekday(.wide))
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(DS.textPrimary)
                Text(date, format: .dateTime.month(.abbreviated).day())
                    .font(.footnote)
                    .foregroundStyle(DS.textSecondary)
            }
            .overlay(alignment: .trailing) {
                if isSyncing {
                    ProgressView()
                        .controlSize(.small)
                        .offset(x: 28)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            DayArrowButton(title: "Next night", icon: "chevron.right") { onShift(1) }
                .disabled(Calendar.current.isDateInToday(date))
        }
    }
}

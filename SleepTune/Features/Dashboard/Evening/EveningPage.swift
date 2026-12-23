import SwiftUI

/// One evening's heart rate against what steps and the hour explain, and what earlier hot evenings led to.
struct EveningPage: View {
    let evening: EveningHeart
    let outlook: EveningOutlook?
    let isTonight: Bool

    private var isHot: Bool { outlook?.isHot(evening.difference) == true }

    var body: some View {
        DetailPage(title: isTonight ? "This evening" : "Evening heart rate") {
            BigValue(value: "\(EveningHeart.text(evening.difference)) bpm",
                     line: isHot ? "Higher than your steps explain" : "About what your steps explain")
            VStack(spacing: 8) {
                EveningCurve(evening: evening, isHot: isHot)
                    .frame(height: 170)
                HStack {
                    if let first = evening.points.first, let last = evening.points.last {
                        Text(first.start, format: .dateTime.hour().minute())
                        Spacer()
                        Text("dashed: expected")
                        Spacer()
                        Text(last.start, format: .dateTime.hour().minute())
                    }
                }
                .font(.caption)
                .foregroundStyle(DS.textSecondary)
            }
            .padding(16)
            .dsCard()
            FactCard {
                if let outlook, let hot = outlook.sleepRise, let other = outlook.otherRise {
                    FactRow("Sleeping HR after hot evenings", "\(EveningHeart.text(hot)) bpm")
                    FactRow("After other evenings", "\(EveningHeart.text(other)) bpm")
                }
                if let outlook {
                    FactRow("Hot evenings, last 90", outlook.hotNights.formatted())
                    FactRow("Counts as hot from", "\(EveningHeart.text(outlook.threshold)) bpm")
                }
                MeasuredRow(text: """
                    Your heart rate from 6 pm until an hour before sleep, minus what is usual for you at that time of day and that many \
                    steps. Workouts and the hour after them are left out. Drinks, a late or heavy meal, coffee, heat, illness and a tense \
                    evening all raise it, and it can't tell them apart.
                    """)
            }
        }
    }
}

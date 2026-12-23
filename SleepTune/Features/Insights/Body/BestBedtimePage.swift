import SwiftUI

struct BestBedtimePage: View {
    let bedtime: BestBedtime
    let regularity: Double?

    private var line: String {
        switch bedtime.confidence {
        case .clear: "HRV is highest when you fall asleep then"
        case .early: "HRV looks highest then, could be luck"
        case .learning: "Your HRV is much the same at any bedtime"
        }
    }

    var body: some View {
        DetailPage(title: "Best bedtime") {
            BigValue(value: bedtime.windowText ?? "None yet", line: line)
            VStack(alignment: .leading, spacing: 12) {
                Text("HRV by when you fell asleep")
                    .font(.footnote)
                    .foregroundStyle(DS.textSecondary)
                BedtimeChart(bedtime: bedtime)
                    .frame(height: 190)
            }
            .padding(14)
            .dsCard()
            FactCard {
                if bedtime.window != nil { FactRow("HRV against other nights", bedtime.gainText) }
                FactRow("Nights compared", bedtime.nights.formatted())
                if let regularity { FactRow("Regularity", "\(regularity.formatted(.number.precision(.fractionLength(0)))) of 100") }
                MeasuredRow(text: """
                    Compares nights by when you fell asleep over the last \(BestBedtime.history), leaving out nights with drinks. Weekends \
                    and slow changes over the months are evened out. Late nights often come with other things, so moving your bedtime may \
                    change less than the bars suggest. Regularity is how often you were asleep or awake at the same time on two days in a \
                    row, over 30 days.
                    """)
            }
        }
    }
}

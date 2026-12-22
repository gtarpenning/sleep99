import SwiftUI

struct SleepDebtPage: View {
    private static let ranges = [SleepDebt.windowNights, 30, 90]

    let viewModel: DashboardViewModel
    @State private var nights = SleepDebt.windowNights
    @State private var shown: SleepDebtSummary?

    var body: some View {
        DetailPage(title: "Sleep debt") {
            if let debt = viewModel.sleepDebt {
                let drawn = shown ?? debt
                BigValue(value: SleepDebt.hoursText(debt.totalDebt), line: debt.limitText)
                VStack(spacing: 14) {
                    DebtChart(ledger: drawn.ledger)
                    Picker("Range", selection: $nights) {
                        ForEach(Self.ranges, id: \.self) { count in
                            Text(count == SleepDebt.windowNights ? "2 weeks" : count == 30 ? "30 nights" : "\(count)").tag(count)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(14)
                .dsCard()
                FactCard {
                    FactRow("You need", DurationText.hoursMinutes(debt.need))
                    if let shortest = drawn.shortestNight {
                        FactRow("Shortest night", DurationText.hoursMinutes(shortest.hours))
                    }
                    if let change = debt.weekChange {
                        FactRow("This week", abs(change) < 0.25 ? "No change" : "\(change > 0 ? "Up" : "Down") \(SleepDebt.hoursText(abs(change)))")
                    }
                    NavigationLink(value: HomeRoute.debtNights) { FactRow(opening: "Every night") }
                        .buttonStyle(.plain)
                    MeasuredRow(text: SleepDebtSummary.explanation)
                }
            }
        }
        .task(id: [nights, viewModel.pastNights.count]) { shown = await viewModel.sleepDebt(nights: nights) }
    }
}

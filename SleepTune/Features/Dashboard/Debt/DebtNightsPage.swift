import SwiftUI

/// Every counted night: how long, how far from what was needed, and the debt after it.
struct DebtNightsPage: View {
    let viewModel: DashboardViewModel
    @State private var debt: SleepDebtSummary?

    var body: some View {
        DetailPage(title: "Every night") {
            if let ledger = debt?.ledger, !ledger.isEmpty {
                VStack(spacing: 0) {
                    DebtNightRow(day: "", slept: "asleep", difference: "to need", debt: "debt")
                        .font(.caption)
                        .foregroundStyle(DS.textSecondary)
                        .padding(.bottom, 8)
                    ForEach(ledger.reversed()) { night in
                        Divider().overlay(DS.border)
                        DebtNightRow(
                            day: night.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()),
                            slept: DurationText.hoursMinutes(night.hours),
                            difference: Self.difference(night),
                            debt: SleepDebt.hoursText(night.debtAfter),
                            isShort: night.delta > SleepDebt.onTargetSlack
                        )
                        .font(.subheadline)
                        .foregroundStyle(DS.textPrimary)
                        .frame(minHeight: 44)
                    }
                }
                .padding(14)
                .dsCard()
            }
        }
        // Again when more nights come in, as during the first import.
        .task(id: viewModel.pastNights.count) { debt = await viewModel.sleepDebt(nights: 90) }
    }

    /// "−1h 5m" for a night that was short.
    private static func difference(_ night: SleepDebtLedgerEntry) -> String {
        guard abs(night.delta) >= 1.0 / 60 else { return "0m" }
        let length = DurationText.hoursMinutes(abs(night.delta)).replacing("0h ", with: "")
        return "\(night.delta > 0 ? "−" : "+")\(length)"
    }
}

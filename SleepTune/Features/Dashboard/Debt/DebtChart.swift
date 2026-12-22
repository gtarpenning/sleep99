import SwiftUI

struct DebtChart: View {
    let ledger: [SleepDebtLedgerEntry]

    private var short: Int { ledger.count { $0.delta > SleepDebt.onTargetSlack } }

    var body: some View {
        VStack(spacing: 8) {
            DebtBars(ledger: ledger, spacing: ledger.count > 30 ? 1 : ledger.count > 14 ? 3 : 8)
                .frame(height: 130)
            HStack {
                if let first = ledger.first { Text(first.date, format: .dateTime.month(.abbreviated).day()) }
                Spacer()
                if let last = ledger.last {
                    Text(Calendar.current.isDateInToday(last.date) ? "Today" : last.date.formatted(.dateTime.month(.abbreviated).day()))
                }
            }
            .font(.caption)
            HStack(spacing: 14) {
                Label("More than you need", systemImage: "square.fill").labelStyle(SwatchLabelStyle(color: DS.quietBar))
                Label("Less", systemImage: "square.fill").labelStyle(SwatchLabelStyle(color: DS.orange))
                Spacer(minLength: 0)
            }
            .font(.footnote)
        }
        .foregroundStyle(DS.textSecondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(short) of \(ledger.count) nights were shorter than you need")
    }
}

import SwiftUI

struct SleepDebtTile: View {
    let debt: SleepDebtSummary

    var body: some View {
        NavigationLink(value: HomeRoute.debt) {
            HomeTile(title: "Sleep debt", value: SleepDebt.hoursText(debt.totalDebt)) {
                DebtBars(ledger: debt.ledger, spacing: 2)
                    .frame(width: 62, height: 24)
            } footer: {
                Text(debt.weekText)
                    .font(.footnote)
                    .foregroundStyle(DS.textSecondary)
            }
        }
        .buttonStyle(.plain)
    }
}

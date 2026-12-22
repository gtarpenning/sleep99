import SwiftUI

/// A bar for every night: up for sleep beyond what was needed, down for sleep
/// that was missing.
struct DebtBars: View {
    let ledger: [SleepDebtLedgerEntry]
    let spacing: Double

    var body: some View {
        Canvas { context, size in
            guard !ledger.isEmpty else { return }
            let slot = (size.width + spacing) / Double(ledger.count)
            let middle = size.height / 2
            // Half an hour still looks small in an even week.
            let most = max(ledger.map { abs($0.delta) }.max() ?? 0, 1)
            context.fill(Path(CGRect(x: 0, y: middle - 0.5, width: size.width, height: 1)), with: .color(DS.connector))
            for (index, night) in ledger.enumerated() {
                let length = max(abs(night.delta) / most * (middle - 1), 2)
                let bar = CGRect(x: Double(index) * slot, y: night.delta > 0 ? middle : middle - length,
                                 width: max(slot - spacing, 1), height: length)
                context.fill(Path(roundedRect: bar, cornerRadius: min(2, bar.width / 2)),
                             with: .color(night.delta > 0 ? DS.orange : DS.quietBar))
            }
        }
        .accessibilityHidden(true)
    }
}

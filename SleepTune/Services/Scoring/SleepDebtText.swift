import Foundation

/// The words sleep debt is shown with.
extension SleepDebtSummary {
    /// Debt now minus debt a week earlier.
    var weekChange: Double? {
        guard let last = ledger.last?.date,
              let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: last) else { return nil }
        return ledger.last { $0.date <= weekAgo }.map { totalDebt - $0.debtAfter }
    }

    /// "Up 1.5h this week"
    var weekText: String {
        guard let weekChange else { return "Over \(nightsCounted.nightsText)" }
        guard abs(weekChange) >= 0.25 else { return "Same as a week ago" }
        return "\(weekChange > 0 ? "Up" : "Down") \(SleepDebt.hoursText(abs(weekChange))) this week"
    }

    /// "Well under your 5h limit"
    var limitText: String {
        let place = switch severity {
        case .low: "Well under"
        case .mild: "Under"
        case .moderate: "Over"
        case .high: "Far over"
        }
        return "\(place) your \(SleepDebt.hoursText(SleepDebt.targetDebt)) limit"
    }

    var shortestNight: SleepDebtLedgerEntry? { ledger.min { $0.hours < $1.hours } }

    static let explanation = """
        What you need comes from your best-rested two weeks of the last 90 nights, with up to half an hour more after \
        a hard day. A short night adds what was missing. Old debt fades by a fifth every night, and a night of enough \
        sleep halves what is left. Nights with little deep and REM sleep count for slightly less. An hour short every \
        night settles at 5 hours, so that is the limit.
        """
}

import SwiftUI

/// "Short sleep cost 15 of the 20 points you lost."
struct LossText: View {
    let cause: ScoreBreakdown.Cause

    private var text: Text {
        switch cause {
        case .almostNothingLost:
            return Text("Almost nothing lost.")
        case .spreadOut(let total):
            return Text("No single thing: the \(total) points you lost are spread out.")
        case .mostly(let reading, let total):
            let points = Text("\(reading.pointsLost)").bold().foregroundStyle(DS.impact(reading.pointsLost))
            return Text("\(reading.metric.lossName(isUnusual: reading.tone == .bad)) cost \(points) of the \(total) points you lost.")
        }
    }

    var body: some View {
        text
            .font(.subheadline)
            .foregroundStyle(DS.textPrimary)
            .multilineTextAlignment(.center)
    }
}

import SwiftUI

struct BodyGroupView: View {
    let findings: BodyFindings

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DSSectionHeader(title: "Your body")
            VStack(spacing: 0) {
                BodyRow(route: findings.forecast.forecasts.isEmpty ? nil : .forecast, icon: "moon.stars", name: "Heart rate forecast",
                        subtitle: findings.forecastLine) {
                    if let progress = findings.forecast.progress {
                        InsightPill(text: "\(progress.nights) of \(progress.needed)")
                    } else {
                        InsightPill(text: findings.forecast.closeText, confidence: .clear, isGood: true)
                    }
                }
                Divider().overlay(DS.border).padding(.horizontal, 14)
                BodyRow(route: findings.bodyAge == nil ? nil : .bodyAge, icon: "figure.run", name: "Body age", subtitle: findings.bodyAgeLine) {
                    if let age = findings.bodyAge?.current { InsightPill(text: age.yearsText, confidence: .clear, isGood: age.difference <= 0) }
                }
                Divider().overlay(DS.border).padding(.horizontal, 14)
                BodyRow(route: findings.bedtime == nil ? nil : .bestBedtime, icon: "bed.double", name: "Best bedtime", subtitle: findings.bedtimeLine) {
                    if let bedtime = findings.bedtime, let text = bedtime.windowText {
                        InsightPill(text: text, confidence: bedtime.confidence, isGood: true)
                    }
                }
                Divider().overlay(DS.border).padding(.horizontal, 14)
                BodyRow(route: findings.workouts.isEmpty ? nil : .workouts, icon: "stopwatch", name: "Recovery and workouts",
                        subtitle: findings.workoutsLine) {
                    if let finding = findings.workouts.compactMap(\.headline).first {
                        InsightPill(text: finding.changeText, confidence: finding.confidence, isGood: finding.isGood)
                    }
                }
            }
            .dsCard()
        }
    }
}

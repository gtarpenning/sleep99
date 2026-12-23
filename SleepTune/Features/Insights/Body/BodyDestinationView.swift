import SwiftUI

struct BodyDestinationView: View {
    let route: BodyRoute
    let findings: BodyFindings

    var body: some View {
        switch route {
        case .forecast:
            if let last = findings.forecast.forecasts.last { ForecastPage(forecast: last, record: findings.forecast) }
        case .bodyAge:
            if let history = findings.bodyAge { BodyAgePage(history: history) }
        case .bestBedtime:
            if let bedtime = findings.bedtime { BestBedtimePage(bedtime: bedtime, regularity: findings.regularity) }
        case .workouts:
            WorkoutsPage(workouts: findings.workouts)
        }
    }
}

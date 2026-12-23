import SwiftUI

/// The evening before the night, next to what was forecast from it.
struct HomeEveningRow: View {
    let evening: EveningHeart?
    let outlook: EveningOutlook?
    let forecast: HeartForecast?

    var body: some View {
        let isHot = evening.map { outlook?.isHot($0.difference) == true } ?? false
        if let forecast {
            SideBySide {
                if let evening { EveningTile(evening: evening, isHot: isHot) }
                ForecastTile(forecast: forecast)
            }
        } else if let evening {
            EveningCard(evening: evening, isHot: isHot)
        }
    }
}

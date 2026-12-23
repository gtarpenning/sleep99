import SwiftUI

/// In the morning: how far the night was from its forecast.
struct ForecastTile: View {
    let forecast: HeartForecast

    var body: some View {
        if let title = forecast.surpriseTitle, let text = forecast.surpriseText {
            NavigationLink(value: HomeRoute.forecast) {
                HomeTile(title: title, value: text, color: forecast.surpriseTone.color) {
                    EmptyView()
                } footer: {
                    RangeTrack(position: forecast.trackPosition, tone: forecast.surpriseTone)
                }
            }
            .buttonStyle(.plain)
        }
    }
}

import SwiftUI

struct HourLabels: View {
    let hours: [Date]
    let timeline: NightTimeline
    @ScaledMetric(relativeTo: .caption) private var height = 16

    var body: some View {
        Canvas { context, size in
            for hour in hours {
                let text = Text(hour, format: .dateTime.hour()).font(.caption).foregroundStyle(DS.textSecondary)
                context.draw(text, at: CGPoint(x: timeline.fraction(hour) * size.width, y: size.height / 2))
            }
        }
        .frame(height: height)
    }
}

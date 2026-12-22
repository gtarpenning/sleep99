import SwiftUI

/// Sleep stages in tall, dimmed lanes with one signal drawn across them, on the
/// same clock.
struct NightChart: View {
    private static let laneHeight = 34.0, spacing = 8.0, axisWidth = 30.0

    let timeline: NightTimeline
    let signal: NightSignal
    let curve: SignalCurve

    /// Hours on the clock, two apart, clear of the edges.
    private var hours: [Date] {
        let calendar = Calendar.current
        guard var hour = calendar.nextDate(after: timeline.interval.start, matching: DateComponents(minute: 0), matchingPolicy: .nextTime)
        else { return [] }
        var hours: [Date] = []
        while hour < timeline.interval.end {
            if calendar.component(.hour, from: hour).isMultiple(of: 2) { hours.append(hour) }
            hour = hour.addingTimeInterval(3600)
        }
        return hours.filter { (0.03...0.97).contains(timeline.fraction($0)) }
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                StageLanes(timeline: timeline, laneHeight: Self.laneHeight, spacing: Self.spacing, showsConnectors: false)
                    .opacity(0.5)
                    .overlay {
                        SignalLine(curve: curve, highlight: signal.highlight(in: curve), interval: timeline.interval)
                    }
                SignalScale(range: curve.range(including: signal.highlight(in: curve))).frame(width: Self.axisWidth)
            }
            .fixedSize(horizontal: false, vertical: true)
            HourLabels(hours: hours, timeline: timeline)
                .padding(.trailing, Self.axisWidth)
        }
        // The scale and hours have to fit beside the drawing.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sleep stages with \(signal.rawValue) over them")
    }
}

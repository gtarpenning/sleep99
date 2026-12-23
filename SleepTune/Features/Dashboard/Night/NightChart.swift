import SwiftUI

/// Sleep stages in tall, dimmed lanes with one or all signals drawn across them,
/// on the same clock. A finger moved along it reads them off.
struct NightChart: View {
    private static let laneHeight = 38.0, spacing = 8.0, axisWidth = 30.0

    let timeline: NightTimeline
    let lines: [NightLine]
    /// How far into the night the finger is, from 0 to 1.
    @State private var scrub: Double?
    @State private var width = 1.0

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
        return hours.filter { (0.05...0.95).contains(timeline.fraction($0)) }
    }

    /// Lines on scales of their own can't share numbers at the side.
    private var axisWidth: Double { lines.count == 1 ? Self.axisWidth : 0 }

    var body: some View {
        VStack(spacing: 12) {
            if !lines.isEmpty { NightReadout(timeline: timeline, lines: lines, scrub: scrub) }
            VStack(spacing: 6) {
                HStack(spacing: 0) {
                    StagesWithSignals(timeline: timeline, lines: lines, laneHeight: Self.laneHeight, spacing: Self.spacing, scrub: scrub)
                        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = max($0, 1) }
                        .contentShape(.rect)
                        .modifier(SidewaysDrag { scrub = fraction($0) } onTap: { scrub = scrub == nil ? fraction($0) : nil } onEnd: { scrub = nil })
                    if lines.count == 1 { SignalScale(range: lines[0].range).frame(width: axisWidth) }
                }
                .fixedSize(horizontal: false, vertical: true)
                HourLabels(hours: hours, timeline: timeline)
                    .padding(.trailing, axisWidth)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityAdjustableAction { step($0 == .increment ? 0.05 : -0.05) }
        }
        // The scale and hours have to fit beside the drawing.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .sensoryFeedback(.selection, trigger: stage)
    }

    private var label: String {
        let names = ["Sleep stages"] + lines.map(\.signal.rawValue)
        return names.formatted()
    }

    private var stage: SleepStage? { scrub.flatMap { timeline.stage(at: timeline.date(at: $0)) } }

    private func step(_ change: Double) {
        let start = change > 0 ? 0.0 : 1.0
        scrub = scrub.map { min(max($0 + change, 0), 1) } ?? start
    }

    private func fraction(_ x: Double) -> Double { min(max(x / width, 0), 1) }
}

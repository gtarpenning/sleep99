import SwiftUI

/// Sleep stages, one lane each, with the changes between them drawn as thin lines.
struct StageLanes: View {
    let timeline: NightTimeline
    var laneHeight = 11.0
    var spacing = 3.0
    var showsConnectors = true

    private var height: Double {
        Double(timeline.lanes.count) * (laneHeight + spacing) - spacing
    }

    var body: some View {
        Canvas { context, size in
            func top(_ stage: SleepStage) -> Double { Double(timeline.lane(of: stage)) * (laneHeight + spacing) }
            func x(_ date: Date) -> Double { timeline.fraction(date) * size.width }

            if showsConnectors {
                var lines = Path()
                for (span, next) in zip(timeline.spans, timeline.spans.dropFirst()) where span.end == next.start {
                    lines.move(to: CGPoint(x: x(next.start), y: top(span.stage) + laneHeight / 2))
                    lines.addLine(to: CGPoint(x: x(next.start), y: top(next.stage) + laneHeight / 2))
                }
                context.stroke(lines, with: .color(DS.connector), lineWidth: 1.5)
            }
            for span in timeline.spans {
                let start = x(span.start)
                // Minutes-long stretches stay visible.
                let width = max(x(span.end) - start - 1, 2.5)
                let rect = CGRect(x: min(start + 0.5, size.width - width), y: top(span.stage), width: width, height: laneHeight)
                context.fill(Path(roundedRect: rect, cornerRadius: min(laneHeight / 2.5, 5, width / 2)),
                             with: .color(DS.stageColor(for: span.stage)))
            }
        }
        .frame(height: height)
    }
}

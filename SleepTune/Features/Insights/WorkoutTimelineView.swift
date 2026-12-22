import SwiftUI

/// The workout, the gap, and falling asleep, to scale.
struct WorkoutTimelineView: View {
    let name: String
    let start: Date
    let end: Date
    let asleep: Date

    /// The bar runs on a little, so sleep has a width.
    private var span: TimeInterval { max(asleep.timeIntervalSince(start), 60) * 1.25 }

    var body: some View {
        VStack(spacing: 10) {
            Canvas { context, size in
                func x(_ date: Date) -> CGFloat { size.width * date.timeIntervalSince(start) / span }
                func block(_ from: CGFloat, _ to: CGFloat, _ color: Color) {
                    let box = CGRect(x: from, y: 0, width: max(to - from, 8), height: size.height)
                    context.fill(Path(roundedRect: box, cornerRadius: 8), with: .color(color))
                }
                var tick = x(end) + 6
                while tick < x(asleep) - 4 {
                    context.fill(Path(CGRect(x: tick, y: 0, width: 3, height: size.height)), with: .color(DS.border))
                    tick += 8
                }
                block(0, x(end), DS.green)
                block(x(asleep), size.width, DS.sleepArc)
            }
            .frame(height: 44)
            HStack {
                VStack(alignment: .leading) {
                    Text(name).foregroundStyle(DS.textPrimary)
                    Text("ended \(end.formatted(date: .omitted, time: .shortened))").foregroundStyle(DS.textSecondary)
                }
                Spacer()
                VStack(alignment: .trailing) {
                    Text("Asleep").foregroundStyle(DS.textPrimary)
                    Text(asleep.formatted(date: .omitted, time: .shortened)).foregroundStyle(DS.textSecondary)
                }
            }
            .font(.footnote)
        }
        .padding(16)
        .dsCard()
        .accessibilityElement(children: .combine)
    }
}

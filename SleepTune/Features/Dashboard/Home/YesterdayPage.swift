import SwiftUI

/// All there is on the day before the night: its activity and its workouts.
struct YesterdayPage: View {
    let readings: [MetricReading]
    let activity: DailyActivitySnapshot?

    var body: some View {
        DetailPage(title: activity?.date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()) ?? "Activity") {
            MetricTable(readings: readings, category: .behavior, showsPoints: false)
            if let activity, !activity.workouts.isEmpty || activity.standMinutes != nil {
                FactCard {
                    ForEach(activity.workouts) { workout in
                        FactRow(name: workout.activityName) {
                            Text("\(HomeMetric.exercise.text(workout.durationMinutes)) at \(HomeMetric.clockText(workout.startDate))")
                        }
                    }
                    if let stand = activity.standMinutes {
                        FactRow("Standing", HomeMetric.exercise.text(stand))
                    }
                }
            }
        }
    }
}

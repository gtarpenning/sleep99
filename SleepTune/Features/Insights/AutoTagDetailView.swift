import SwiftUI

/// Why a tag was set last night, and the way to take it off.
struct AutoTagDetailView: View {
    let viewModel: InsightsViewModel
    let tag: AutoTag

    private var found: InsightsViewModel.LastNightTag? { viewModel.lastNightTags.first { $0.tag == tag } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.title.bold())
                        .foregroundStyle(DS.textPrimary)
                    if let night = viewModel.lastNight, let found {
                        Text(tag.reason(found.reading, night: night))
                            .font(.subheadline)
                            .foregroundStyle(DS.textSecondary)
                    }
                }
                if tag == .lateWorkout {
                    if let workout = viewModel.lastWorkout, let asleep = viewModel.lastNight?.time(\.bedtime),
                       asleep > workout.endDate {
                        WorkoutTimelineView(name: workout.activityName, start: workout.startDate,
                                            end: workout.endDate, asleep: asleep)
                    }
                    LateWorkoutLimitView(store: viewModel.autoTagStore, usualBedtime: viewModel.lastNight?.time(\.usualBedtime))
                }
                if let found, let night = viewModel.lastNight {
                    Button(found.isRemoved ? "Tag it again" : tag == .lateWorkout ? "Not a late workout" : "Take this tag off") {
                        viewModel.autoTagStore.setRemoved(!found.isRemoved, tag: tag, on: night.date)
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(DS.purple)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(20)
        }
        .background(DS.bg)
        .navigationTitle(tag.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var title: String {
        guard let found else { return "Not tagged last night" }
        return found.isRemoved ? "Taken off" : "Tagged for you"
    }
}

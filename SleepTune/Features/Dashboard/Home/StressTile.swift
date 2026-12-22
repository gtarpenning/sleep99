import SwiftUI

struct StressTile: View {
    let stress: SleepStress

    var body: some View {
        NavigationLink(value: HomeRoute.metric(.stress, .recovery)) {
            HomeTile(title: HomeMetric.stress.name, value: HomeMetric.stress.text(stress.minutes)) {
                EmptyView()
            } footer: {
                StressStrip(slices: stress.slices)
            }
        }
        .buttonStyle(.plain)
    }
}
